#!/usr/bin/env python3
"""HOF Audio Pipeline — batch match, compress, index, and upload sermon audio.

Zero third-party Python packages required (uses stdlib + local ffmpeg/ffprobe).
Supports:
  1. Scanning a local folder or Telegram Desktop export (result.json / messages*.html).
  2. Matching recordings against HOF YouTube series & video IDs.
  3. Transcoding speech-optimized Data Saver (32k .m4a) & Standard (64k .mp3) audio.
  4. Generating portable audio_index.json consumed by YouTubeMessagesRepository.
  5. Uploading directly to Supabase Storage (free cardless starter) or S3-compatible
     storage such as Cloudflare R2 (zero egress for full church deployment).
"""

from __future__ import annotations

import argparse
import datetime
import difflib
import hashlib
import hmac
import html as html_lib
import json
import mimetypes
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from typing import Any, Dict, List, Optional, Tuple


AUDIO_EXTENSIONS = {'.mp3', '.m4a', '.aac', '.wav', '.ogg', '.flac', '.opus'}

_SPEAKER_TITLE_RE = re.compile(
    r"^\s*((?:rev(?:'?d)?|pastor|pst|minister|dr|bishop|apostle|evang(?:elist)?|deacon)\.?\s+[^–—\-:]{2,45}?)\s*(?:[–—:]|-(?=\s|\w))\s+(.+?)\s*$",
    re.I,
)
_SPEAKER_TAIL_RE = re.compile(
    r"\s*(?:[-–—,|]*\s*)?\b((?:rev(?:'?d)?|pastor|pst|minister)\.?\s+(?:[A-Z][a-z']+(?:\s+[A-Z][a-z']+){1,2}))\s*$",
    re.I,
)
_ROMAN_MAP = {
    'i': 1, 'ii': 2, 'iii': 3, 'iv': 4, 'v': 5,
    'vi': 6, 'vii': 7, 'viii': 8, 'ix': 9, 'x': 10,
}


def normalize_speaker_name(raw_speaker: str) -> str:
    s = re.sub(r'\s+', ' ', raw_speaker).strip(" -–—,:.")
    if not s:
        return ''
    low = s.lower()
    if 'peter' in low and 'alabi' in low:
        return 'Rev. Peter Alabi'
    if 'funlola' in low and 'alabi' in low:
        return 'Pastor Funlola Alabi'
    if s.isupper() or s.islower():
        s = ' '.join(w if w.upper() in {'HOF', 'HCM'} else w.capitalize() for w in s.split())
    s = re.sub(r"\bRev'?d\.?\b", 'Rev.', s, flags=re.I)
    s = re.sub(r'\bRev\b(?!\.)', 'Rev.', s, flags=re.I)
    return s


def _smart_case_title(title: str) -> str:
    letters = [c for c in title if c.isalpha()]
    if not letters:
        return title
    upper_ratio = sum(1 for c in letters if c.isupper()) / len(letters)
    if upper_ratio < 0.78:
        return title
    acronyms = {'HOF', 'HCM', 'DOT', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'TV'}
    minor = {'a', 'an', 'and', 'as', 'at', 'by', 'for', 'from', 'in', 'into', 'of', 'on', 'or', 'the', 'to', 'with'}
    words = title.split()
    out: List[str] = []
    for idx, word in enumerate(words):
        stripped = re.sub(r'^[^A-Za-z0-9]+|[^A-Za-z0-9]+$', '', word)
        up = stripped.upper()
        low = stripped.lower()
        if up in acronyms:
            out.append(word.upper())
        elif idx > 0 and idx < len(words) - 1 and low in minor:
            out.append(word.lower())
        else:
            # Capitalize first alphabetic char inside punctuation like "(CONVICTION"
            out.append(re.sub(r'[A-Za-z]+', lambda m: m.group(0).capitalize(), word, count=1))
    return ' '.join(out)


def split_speaker_and_title(raw_title: str, fallback_stem: str = '') -> Tuple[str, str]:
    """Extracts clean (speaker, sermon_title) and strips Telegram ID/filename noise."""
    cleaned = re.sub(r'\.(?:mp3|m4a|aac|wav|ogg|flac|opus)$', '', (raw_title or fallback_stem), flags=re.I)
    cleaned = re.sub(r'^\d+_', '', cleaned).strip()
    cleaned = cleaned.replace('_', ' ')
    cleaned = re.sub(r'\s+', ' ', cleaned).strip()

    speaker = ''
    title = cleaned

    m_prefix = _SPEAKER_TITLE_RE.match(cleaned)
    if m_prefix:
        speaker = normalize_speaker_name(m_prefix.group(1))
        title = m_prefix.group(2).strip()
    else:
        m_tail = _SPEAKER_TAIL_RE.search(cleaned)
        if m_tail:
            cand_speaker = normalize_speaker_name(m_tail.group(1))
            leftover = cleaned[:m_tail.start()].strip(' -–—,|')
            if cand_speaker and len(leftover) >= 4:
                speaker = cand_speaker
                title = leftover

    if not speaker:
        low = title.lower()
        if 'funlola' in low:
            speaker = 'Pastor Funlola Alabi'
        else:
            speaker = 'Rev. Peter Alabi'

    final_title = _smart_case_title(title or cleaned or fallback_stem)
    return speaker, final_title


def normalize_text(text: str) -> str:
    text = text.lower()
    text = text.replace('hofchurchglobal', ' ')
    text = re.sub(
        r"\b(?:rev(?:'?d)?|pastor|pst|minister|dr)\.?\s+(?:peter\s+(?:ayo\s+)?alabi|funlola\s+alabi)\b",
        ' ',
        text,
    )
    text = re.sub(r"\b(rev(?:'?d)?|pastor|pst|minister|dr)\.?\s+", ' ', text)
    text = re.sub(r'[^a-z0-9]+', ' ', text)
    return re.sub(r'\s+', ' ', text).strip()


def extract_part_number(text: str) -> Optional[int]:
    m = re.search(r'\b(?:part|pt|day|lesson|session|ep|episode)\s*[-_#.:]*\s*(\d+)\b', text, re.I)
    if m:
        return int(m.group(1))
    m_rom = re.search(r'\b(x|ix|viii|vii|vi|v|iv|iii|ii|i)\b(?:\s*$|\s*[-–—,(])', text.lower())
    if m_rom:
        return _ROMAN_MAP.get(m_rom.group(1))
    m_end = re.search(r'\b(\d{1,2})\s*$', re.sub(r'\([^)]*\)', '', text).strip())
    if m_end:
        return int(m_end.group(1))
    return None


def extract_youtube_id(text: str) -> Optional[str]:
    patterns = [
        r'(?:youtu\.be/|youtube\.com/(?:watch\?.*v=|live/|shorts/|embed/))([A-Za-z0-9_-]{11})',
        r'\[([A-Za-z0-9_-]{11})\]',
    ]
    for pat in patterns:
        m = re.search(pat, text)
        if m:
            return m.group(1)
    return None


def parse_dart_catalog(repo_root: Path) -> Tuple[Dict[str, str], List[Dict[str, str]]]:
    """Extracts official playlist IDs and fallback video entries from YouTubeMessagesRepository."""
    repo_file = repo_root / 'lib/core/services/repositories/youtube_messages_repository.dart'
    if not repo_file.exists():
        return {}, []

    content = repo_file.read_text(encoding='utf-8', errors='replace')
    playlist_map: Dict[str, str] = {}
    for m in re.finditer(r"'(series_[^']+)':\s*'([A-Za-z0-9_-]{12,})'", content):
        playlist_map[m.group(2)] = m.group(1)

    catalog: List[Dict[str, str]] = []
    seen: set[str] = set()
    # Extract entries in authenticSeriesData maps: {'id': '...', 'title': '...'}
    entry_pat = re.compile(
        r"\{[^}]*?'id'\s*:\s*'([A-Za-z0-9_-]{11})'[^}]*?'title'\s*:\s*'([^']+)'",
        re.S,
    )
    for m in entry_pat.finditer(content):
        vid = m.group(1)
        if vid in seen:
            continue
        seen.add(vid)
        catalog.append({
            'youtube_id': vid,
            'title': m.group(2),
            'series_id': '',
        })
    return playlist_map, catalog


def fetch_live_playlist_catalog(playlist_map: Dict[str, str], limit_playlists: int = 0) -> List[Dict[str, str]]:
    """Fetches current video IDs and titles from YouTube playlists via HTTPS."""
    results: List[Dict[str, str]] = []
    seen: set[str] = set()
    items = list(playlist_map.items())
    if limit_playlists > 0:
        items = items[:limit_playlists]

    headers = {
        'User-Agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36',
        'Accept-Language': 'en-US,en;q=0.9',
    }

    def fetch_one(pair: Tuple[str, str]) -> List[Dict[str, str]]:
        playlist_id, series_id = pair
        url = f'https://www.youtube.com/playlist?list={playlist_id}'
        found: List[Dict[str, str]] = []
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=15) as resp:
                body = resp.read().decode('utf-8', errors='replace')
            for marker in ('"playlistVideoRenderer":', '"lockupViewModel":'):
                chunks = body.split(marker)[1:]
                for chunk in chunks:
                    vm = re.search(r'"(?:videoId|contentId)":\s*"([A-Za-z0-9_-]{11})"', chunk)
                    if not vm:
                        continue
                    vid = vm.group(1)
                    tm = (
                        re.search(r'"title":\s*\{\s*"runs":\s*\[\s*\{\s*"text":\s*"([^"]+)"', chunk)
                        or re.search(r'"title":\s*\{\s*"content":\s*"([^"]+)"', chunk)
                        or re.search(r'"accessibilityData":\s*\{\s*"label":\s*"([^"]+)"', chunk)
                        or re.search(r'"accessibilityContext":\s*\{\s*"label":\s*"([^"]+)"', chunk)
                    )
                    title = tm.group(1) if tm else ''
                    title = html_lib.unescape(title.replace('\\"', '"'))
                    title = re.sub(r'\s+by\s+Heritage of Faith.*$', '', title, flags=re.I).strip()
                    found.append({
                        'youtube_id': vid,
                        'title': title,
                        'series_id': series_id,
                    })
        except Exception as exc:
            print(f'[warn] Could not fetch playlist {playlist_id}: {exc}', file=sys.stderr)
        return found

    with ThreadPoolExecutor(max_workers=8) as pool:
        for batch in pool.map(fetch_one, items):
            for entry in batch:
                vid = entry['youtube_id']
                if vid in seen:
                    continue
                seen.add(vid)
                results.append(entry)
    return results


def _parse_telegram_date_attr(block: str) -> str:
    m_attr = re.search(r'<div[^>]*class="[^"]*date details[^"]*"[^>]*title="([^"]+)"', block)
    raw = m_attr.group(1).strip() if m_attr else ''
    if not raw:
        m_any = re.search(r'title="(\d{1,2}[^"]+)"', block)
        raw = m_any.group(1).strip() if m_any else ''
    if not raw:
        return ''

    date_part = raw.split(',')[0].strip()
    for fmt in ('%d %B %Y', '%d %b %Y', '%d.%m.%Y', '%Y-%m-%d'):
        try:
            return datetime.datetime.strptime(date_part, fmt).strftime('%Y-%m-%d')
        except ValueError:
            continue

    m_eu = re.search(r'(\d{2}\.\d{2}\.\d{4})', raw)
    if m_eu:
        try:
            return datetime.datetime.strptime(m_eu.group(1), '%d.%m.%Y').strftime('%Y-%m-%d')
        except ValueError:
            pass
    return ''


def _extract_msg_numeric_id(src: Path) -> int:
    m = re.match(r'^(\d+)_', src.name)
    return int(m.group(1)) if m else 0


def parse_telegram_exports(
    input_dir: Path,
) -> Tuple[Dict[Path, Dict[str, str]], List[Dict[str, str]]]:
    """Parses Telegram Desktop exports recursively (result.json or messages*.html)."""
    metadata_by_path: Dict[Path, Dict[str, str]] = {}
    skipped_missing: List[Dict[str, str]] = []
    seen_missing: set[Tuple[str, str]] = set()

    for json_export in sorted(input_dir.rglob('result.json')):
        try:
            data = json.loads(json_export.read_text(encoding='utf-8'))
            for msg in data.get('messages', []):
                rel_file = msg.get('file') or ''
                if not rel_file:
                    continue
                full_path = (json_export.parent / rel_file).resolve()
                raw_text = msg.get('text', '')
                if isinstance(raw_text, list):
                    raw_text = ''.join(
                        part.get('text', '') if isinstance(part, dict) else str(part)
                        for part in raw_text
                    )
                title = (msg.get('title') or '').strip()
                performer = (msg.get('performer') or '').strip()
                caption = raw_text.strip()
                caption_lines = [ln.strip() for ln in caption.splitlines() if ln.strip()]
                combined_title = title or (caption_lines[0] if caption_lines else full_path.stem)
                metadata_by_path[full_path] = {
                    'title': combined_title,
                    'speaker': performer,
                    'date': (msg.get('date') or '')[:10],
                    'caption': caption,
                }
        except Exception as exc:
            print(f'[warn] Failed parsing Telegram {json_export.name}: {exc}', file=sys.stderr)

    audio_ext_group = '|'.join(ext.lstrip('.') for ext in sorted(AUDIO_EXTENSIONS))
    href_re = re.compile(rf'href="([^"]+\.(?:{audio_ext_group}))"', re.I)

    for html_file in sorted(input_dir.rglob('messages*.html')):
        try:
            raw_html = html_file.read_text(encoding='utf-8', errors='replace')
            blocks = re.split(r'<div class="message default[^"]*"', raw_html)[1:]
            for blk in blocks:
                title_m = re.search(r'<div class="title bold"[^>]*>\s*(.*?)\s*</div>', blk, re.S)
                text_m = re.search(r'<div class="text"[^>]*>\s*(.*?)\s*</div>', blk, re.S)
                status_m = re.search(r'<div class="status details"[^>]*>\s*(.*?)\s*</div>', blk, re.S)
                raw_title = html_lib.unescape(re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', title_m.group(1)))).strip() if title_m else ''
                raw_caption = html_lib.unescape(re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', text_m.group(1)))).strip() if text_m else ''
                raw_status = html_lib.unescape(re.sub(r'\s+', ' ', status_m.group(1))).strip() if status_m else ''
                iso_date = _parse_telegram_date_attr(blk)

                href_m = href_re.search(blk)
                if not href_m:
                    if 'media_audio_file' in blk or 'media_voice_message' in blk:
                        any_href = re.search(r'href="([^"]+)"', blk)
                        if any_href and any_href.group(1).startswith('#go_to_message'):
                            continue
                        key = (iso_date, raw_title)
                        if raw_title and key not in seen_missing:
                            seen_missing.add(key)
                            skipped_missing.append({
                                'date': iso_date,
                                'title': raw_title,
                                'size_label': raw_status,
                                'source_html': str(html_file.relative_to(input_dir)),
                            })
                    continue

                rel = urllib.parse.unquote(html_lib.unescape(href_m.group(1)))
                if rel.startswith('#'):
                    continue
                full_path = (html_file.parent / rel).resolve()
                metadata_by_path.setdefault(full_path, {
                    'title': (raw_title or raw_caption or full_path.stem).strip(),
                    'speaker': '',
                    'date': iso_date,
                    'caption': raw_caption.strip(),
                })
        except Exception as exc:
            print(f'[warn] Failed parsing {html_file.name}: {exc}', file=sys.stderr)

    return metadata_by_path, skipped_missing


def deduplicate_audio_files(
    audio_files: List[Path],
    tg_meta: Dict[Path, Dict[str, str]],
) -> Tuple[List[Path], int]:
    """Deduplicates identical recordings across multiple Telegram export folders."""
    chosen: Dict[Tuple[str, int], Path] = {}
    duplicates = 0
    # Reverse-sorted paths prefer higher-numbered export dirs like ..._2 over ...
    for src in sorted(audio_files, key=lambda p: str(p), reverse=True):
        try:
            size_bytes = src.stat().st_size
        except OSError:
            continue
        dedupe_key = (src.name.lower(), size_bytes)
        if dedupe_key in chosen:
            existing = chosen[dedupe_key]
            existing_score = (1 if tg_meta.get(existing, {}).get('date') else 0) + (1 if existing in tg_meta else 0)
            cand_score = (1 if tg_meta.get(src, {}).get('date') else 0) + (1 if src in tg_meta else 0)
            if cand_score > existing_score:
                chosen[dedupe_key] = src
            duplicates += 1
        else:
            chosen[dedupe_key] = src

    def sort_key(src: Path) -> Tuple[str, int, str]:
        date_val = tg_meta.get(src, {}).get('date', '') or '0000-00-00'
        return (date_val, _extract_msg_numeric_id(src), src.name.lower())

    unique_files = sorted(chosen.values(), key=sort_key, reverse=True)
    return unique_files, duplicates


def probe_duration_seconds(audio_path: Path) -> int:
    ffprobe = shutil.which('ffprobe')
    if not ffprobe:
        return 0
    try:
        out = subprocess.check_output(
            [
                ffprobe,
                '-v', 'error',
                '-show_entries', 'format=duration',
                '-of', 'default=noprint_wrappers=1:nokey=1',
                str(audio_path),
            ],
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        return max(0, int(round(float(out))))
    except Exception:
        return 0


def transcode_audio(src: Path, dst: Path, codec: str, bitrate: str, mono: bool = True) -> None:
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        raise RuntimeError('ffmpeg not found in PATH. Install ffmpeg to transcode audio.')
    dst.parent.mkdir(parents=True, exist_ok=True)
    cmd = [ffmpeg, '-y', '-v', 'error', '-i', str(src), '-vn']
    if mono:
        cmd.extend(['-ac', '1'])
    if codec == 'aac':
        cmd.extend(['-c:a', 'aac', '-b:a', bitrate, '-movflags', '+faststart'])
    elif codec == 'mp3':
        cmd.extend(['-c:a', 'libmp3lame', '-b:a', bitrate])
    else:
        cmd.extend(['-c:a', 'copy'])
    cmd.append(str(dst))
    subprocess.check_call(cmd)


_MATCH_STOPWORDS = {
    'a', 'an', 'and', 'as', 'at', 'by', 'for', 'from', 'in', 'into',
    'is', 'of', 'on', 'or', 'part', 'pt', 'series', 'sermon', 'the', 'to', 'with',
}


def _strip_youtube_metadata_tail(title: str) -> str:
    head = title.split('|')[0]
    head = re.split(r'\s+[-–—]\s+(?:day\s+\d+|hcm\s+\d{4}|heritage\s+camp|\d{1,2}(?:st|nd|rd|th)?\s+[a-z]+)', head, maxsplit=1, flags=re.I)[0]
    return head.strip(' -–—')


def best_catalog_match(
    title: str,
    filename: str,
    caption: str,
    catalog: List[Dict[str, str]],
) -> Tuple[Optional[Dict[str, str]], float]:
    direct_id = extract_youtube_id(f'{filename} {caption}')
    if direct_id:
        for item in catalog:
            if item['youtube_id'] == direct_id:
                return item, 1.0
        return {'youtube_id': direct_id, 'title': title, 'series_id': ''}, 1.0

    query_norm = normalize_text(title or filename)
    if not query_norm:
        return None, 0.0
    query_part = extract_part_number(f'{title} {filename}')

    best_item = None
    best_score = 0.0
    q_tokens = set(query_norm.split())
    q_sig = {t for t in (q_tokens - _MATCH_STOPWORDS) if not t.isdigit()}

    for item in catalog:
        c_title = item.get('title', '')
        c_variants = {normalize_text(c_title), normalize_text(_strip_youtube_metadata_tail(c_title))}
        c_variants.discard('')
        if not c_variants:
            continue

        c_part = extract_part_number(c_title)
        item_best = 0.0
        for c_norm in c_variants:
            c_tokens = set(c_norm.split())
            c_sig = {t for t in (c_tokens - _MATCH_STOPWORDS) if not t.isdigit()}
            if q_sig and c_sig:
                sig_recall = len(q_sig & c_sig) / len(q_sig)
                if len(q_sig & c_sig) == 0 or (len(q_sig) >= 2 and sig_recall < 0.5):
                    continue
            else:
                sig_recall = 0.0

            seq_ratio = difflib.SequenceMatcher(None, query_norm, c_norm).ratio()
            overlap = len(q_tokens & c_tokens) / max(1, len(q_tokens | c_tokens))
            score = max(0.55 * seq_ratio + 0.45 * overlap, 0.55 * seq_ratio + 0.45 * sig_recall)
            if query_norm == c_norm:
                score = 1.0
            if query_part is not None and c_part is not None:
                if query_part == c_part:
                    score += 0.15
                else:
                    score -= 0.25
            if score > item_best:
                item_best = score

        if item_best > best_score:
            best_score = item_best
            best_item = item

    return best_item, min(1.0, best_score)


def _content_type_for(local_file: Path) -> str:
    """Returns canonical MIME type for audio assets and JSON manifests."""
    ext = local_file.suffix.lower()
    if ext == '.json':
        return 'application/json'
    if ext == '.m4a':
        return 'audio/mp4'
    if ext == '.mp3':
        return 'audio/mpeg'
    mime, _ = mimetypes.guess_type(local_file.name)
    return mime or 'application/octet-stream'


def upload_to_supabase(local_file: Path, object_key: str) -> None:
    supa_url = os.environ.get('SUPABASE_URL', '').rstrip('/')
    supa_key = os.environ.get('SUPABASE_SERVICE_KEY', '').strip()
    bucket = os.environ.get('SUPABASE_BUCKET', 'hof-audio').strip()
    if not supa_url or not supa_key:
        raise RuntimeError('Set SUPABASE_URL and SUPABASE_SERVICE_KEY environment variables.')

    content_type = _content_type_for(local_file)
    endpoint = f'{supa_url}/storage/v1/object/{bucket}/{urllib.parse.quote(object_key)}'
    data = local_file.read_bytes()
    headers = {
        'apikey': supa_key,
        'Content-Type': content_type,
        'x-upsert': 'true',
    }
    if not supa_key.startswith('sb_secret_'):
        headers['Authorization'] = f'Bearer {supa_key}'
    req = urllib.request.Request(
        endpoint,
        data=data,
        method='POST',
        headers=headers,
    )
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            if resp.status >= 300:
                raise RuntimeError(f'Supabase upload failed ({resp.status}) for {object_key}')
    except urllib.error.HTTPError as err:
        detail = err.read().decode('utf-8', errors='replace')
        raise RuntimeError(f'Supabase HTTP {err.code} for {object_key}: {detail}') from err


def s3_sigv4_put(
    local_file: Path,
    object_key: str,
    endpoint_url: str,
    bucket: str,
    access_key: str,
    secret_key: str,
    region: str = 'auto',
) -> None:
    """Uploads an object to Cloudflare R2 / S3 using AWS Signature V4 (stdlib only)."""
    parsed = urllib.parse.urlparse(endpoint_url.rstrip('/'))
    host = parsed.netloc
    canonical_uri = '/' + bucket + '/' + urllib.parse.quote(object_key, safe='/~-._')
    payload = local_file.read_bytes()
    payload_hash = hashlib.sha256(payload).hexdigest()

    now = datetime.datetime.now(datetime.timezone.utc)
    amz_date = now.strftime('%Y%m%dT%H%M%SZ')
    date_stamp = now.strftime('%Y%m%d')
    content_type = _content_type_for(local_file)

    canonical_headers = (
        f'content-type:{content_type}\n'
        f'host:{host}\n'
        f'x-amz-content-sha256:{payload_hash}\n'
        f'x-amz-date:{amz_date}\n'
    )
    signed_headers = 'content-type;host;x-amz-content-sha256;x-amz-date'
    canonical_request = (
        f'PUT\n{canonical_uri}\n\n{canonical_headers}\n{signed_headers}\n{payload_hash}'
    )
    credential_scope = f'{date_stamp}/{region}/s3/aws4_request'
    string_to_sign = (
        f'AWS4-HMAC-SHA256\n{amz_date}\n{credential_scope}\n'
        f'{hashlib.sha256(canonical_request.encode("utf-8")).hexdigest()}'
    )

    def sign(key: bytes, msg: str) -> bytes:
        return hmac.new(key, msg.encode('utf-8'), hashlib.sha256).digest()

    k_date = sign(('AWS4' + secret_key).encode('utf-8'), date_stamp)
    k_region = sign(k_date, region)
    k_service = sign(k_region, 's3')
    k_signing = sign(k_service, 'aws4_request')
    signature = hmac.new(k_signing, string_to_sign.encode('utf-8'), hashlib.sha256).hexdigest()

    auth_header = (
        f'AWS4-HMAC-SHA256 Credential={access_key}/{credential_scope}, '
        f'SignedHeaders={signed_headers}, Signature={signature}'
    )
    target_url = f'{parsed.scheme}://{host}{canonical_uri}'
    req = urllib.request.Request(
        target_url,
        data=payload,
        method='PUT',
        headers={
            'Content-Type': content_type,
            'x-amz-content-sha256': payload_hash,
            'x-amz-date': amz_date,
            'Authorization': auth_header,
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            if resp.status >= 300:
                raise RuntimeError(f'R2/S3 upload failed ({resp.status}) for {object_key}')
    except urllib.error.HTTPError as err:
        detail = err.read().decode('utf-8', errors='replace')
        raise RuntimeError(f'R2/S3 HTTP {err.code} for {object_key}: {detail}') from err


def upload_file(target: str, local_file: Path, object_key: str) -> None:
    if target == 'supabase':
        upload_to_supabase(local_file, object_key)
        return
    if target == 'r2':
        account_id = os.environ.get('R2_ACCOUNT_ID', '').strip()
        bucket = os.environ.get('R2_BUCKET', 'hof-audio').strip()
        access_key = os.environ.get('R2_ACCESS_KEY_ID', '').strip()
        secret_key = os.environ.get('R2_SECRET_ACCESS_KEY', '').strip()
        if not all([account_id, access_key, secret_key]):
            raise RuntimeError(
                'Set R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY (and optional R2_BUCKET).'
            )
        endpoint = f'https://{account_id}.r2.cloudflarestorage.com'
        s3_sigv4_put(local_file, object_key, endpoint, bucket, access_key, secret_key)
        return
    raise ValueError(f'Unsupported upload target: {target}')


def _upload_manifest_assets(
    upload_target: str,
    output_dir: Path,
    manifest_path: Path,
    manifest_items: List[Dict[str, Any]],
) -> None:
    """Uploads every track referenced in manifest_items plus audio_index.json."""
    uploaded_keys: set[str] = set()
    unique_keys = [
        key
        for item in manifest_items
        for key in (item['data_saver_url'], item['audio_url'])
        if key and key not in uploaded_keys and not uploaded_keys.add(key)
    ]
    total_files = len(unique_keys)
    print(f'\nUploading {total_files} tracks + manifest to {upload_target}...')
    for idx, key in enumerate(unique_keys, start=1):
        upload_file(upload_target, output_dir / key, key)
        print(f'  [{idx}/{total_files}] uploaded {key}')
    upload_file(upload_target, manifest_path, 'audio_index.json')
    print('  uploaded audio_index.json\nDone!')


def _bitrate_kbps(bitrate: str, fallback: int = 32) -> int:
    m = re.search(r'(\d+)', bitrate)
    return int(m.group(1)) if m else fallback


def main() -> int:
    parser = argparse.ArgumentParser(description='Build portable audio_index.json for HOF Church App.')
    parser.add_argument('--input-dir', default='', help='Folder with MP3/M4A files or Telegram export.')
    parser.add_argument('--output-dir', default='build/audio_dist', help='Prepared output directory.')
    parser.add_argument('--base-url', default='', help='Public HTTPS base URL where output files will live.')
    parser.add_argument('--fetch-playlists', action='store_true', help='Fetch live YouTube playlist titles for matching.')
    parser.add_argument('--catalog-file', default='', help='Optional JSON file to load/save fetched YouTube catalog.')
    parser.add_argument('--min-score', type=float, default=0.58, help='Fuzzy match threshold (0.0 - 1.0).')
    parser.add_argument('--saver-only', action='store_true', help='Only generate Data Saver .m4a (saves ~65%% storage).')
    parser.add_argument('--saver-bitrate', default='32k', help='Bitrate for Data Saver .m4a (e.g. 32k or 24k).')
    parser.add_argument('--max-file-mb', type=float, default=48.0, help='Re-compress single .m4a at 24k if it exceeds this MB cap (default 48 MB for Supabase 50 MB limit).')
    parser.add_argument('--no-transcode', action='store_true', help='Copy original audio files instead of running ffmpeg.')
    parser.add_argument('--include-unmatched', action='store_true', help='Include unmatched audio files with metadata so they still play.')
    parser.add_argument('--manual-matches', default='', help='Optional JSON file mapping filename -> youtube_id.')
    parser.add_argument('--jobs', type=int, default=4, help='Parallel ffmpeg/ffprobe workers.')
    parser.add_argument('--limit', type=int, default=0, help='Process only the newest N sermons (0 = all).')
    parser.add_argument('--max-size-mb', type=float, default=0.0, help='Stop once generated audio reaches this MB ceiling (e.g. 950 for Supabase Free).')
    parser.add_argument('--dry-run', action='store_true', help='Analyze, match, and estimate storage sizes without transcoding audio.')
    parser.add_argument('--upload-only', action='store_true', help='Upload an already-prepared output_dir/audio_index.json and tracks without re-scanning.')
    parser.add_argument('--upload-to', choices=['none', 'supabase', 'r2'], default='none', help='Upload generated files & manifest.')
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parents[2]
    output_dir = Path(args.output_dir).expanduser().resolve()

    if args.upload_only:
        if args.upload_to == 'none':
            print('[error] --upload-only requires --upload-to supabase|r2', file=sys.stderr)
            return 1
        manifest_path = output_dir / 'audio_index.json'
        if not manifest_path.exists():
            print(f'[error] Manifest not found: {manifest_path}', file=sys.stderr)
            return 1
        manifest_obj = json.loads(manifest_path.read_text(encoding='utf-8'))
        if args.base_url.strip():
            base = args.base_url.strip()
            manifest_obj['base_url'] = base if base.endswith('/') else base + '/'
            manifest_path.write_text(json.dumps(manifest_obj, indent=2), encoding='utf-8')
        _upload_manifest_assets(
            args.upload_to,
            output_dir,
            manifest_path,
            manifest_obj.get('items', []),
        )
        return 0

    if not args.input_dir.strip():
        print('[error] --input-dir is required unless --upload-only is specified.', file=sys.stderr)
        return 1
    input_dir = Path(args.input_dir).expanduser().resolve()
    if not input_dir.is_dir():
        print(f'[error] Input directory not found: {input_dir}', file=sys.stderr)
        return 1

    playlist_map, catalog = parse_dart_catalog(repo_root)
    known_ids = {item['youtube_id'] for item in catalog}
    catalog_cache_path = Path(args.catalog_file).expanduser().resolve() if args.catalog_file else None
    if catalog_cache_path and catalog_cache_path.exists() and not args.fetch_playlists:
        cached = json.loads(catalog_cache_path.read_text(encoding='utf-8'))
        for item in cached:
            if item.get('youtube_id') and item['youtube_id'] not in known_ids:
                catalog.append(item)
                known_ids.add(item['youtube_id'])
        print(f'Loaded {len(catalog)} YouTube reference entries from {catalog_cache_path.name}.')
    elif args.fetch_playlists and playlist_map:
        print(f'Fetching live titles across {len(playlist_map)} HOF playlists...')
        live_items = fetch_live_playlist_catalog(playlist_map)
        for item in live_items:
            if item['youtube_id'] not in known_ids:
                catalog.append(item)
                known_ids.add(item['youtube_id'])
        print(f'Loaded {len(catalog)} YouTube reference entries.')
        if catalog_cache_path:
            catalog_cache_path.parent.mkdir(parents=True, exist_ok=True)
            catalog_cache_path.write_text(json.dumps(catalog, indent=2), encoding='utf-8')
            print(f'Saved YouTube catalog cache -> {catalog_cache_path}')

    manual_overrides: Dict[str, str] = {}
    if args.manual_matches:
        override_path = Path(args.manual_matches).expanduser().resolve()
        if override_path.exists():
            manual_overrides = json.loads(override_path.read_text(encoding='utf-8'))

    tg_meta, skipped_missing = parse_telegram_exports(input_dir)
    raw_audio_files = sorted(
        p.resolve()
        for p in input_dir.rglob('*')
        if p.is_file() and p.suffix.lower() in AUDIO_EXTENSIONS
    )
    if not raw_audio_files:
        print(f'[error] No audio files found in {input_dir}', file=sys.stderr)
        return 1

    audio_files, dup_count = deduplicate_audio_files(raw_audio_files, tg_meta)
    print(f'Found {len(audio_files)} unique audio files (deduplicated {dup_count} duplicate copies).')
    if skipped_missing:
        print(f'Note: {len(skipped_missing)} Telegram audio posts had no local file (typically > export size limit).')

    if args.limit > 0:
        audio_files = audio_files[:args.limit]
        print(f'Limiting run to newest {len(audio_files)} sermons (--limit {args.limit}).')

    jobs = max(1, args.jobs)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        durations = list(pool.map(probe_duration_seconds, audio_files))

    saver_bitrate = args.saver_bitrate.strip() or '32k'
    saver_kbps = _bitrate_kbps(saver_bitrate, 32)
    unmatched: List[Dict[str, Any]] = []
    used_ids: set[str] = set()
    used_slugs: set[str] = set()
    work_items: List[Dict[str, Any]] = []

    for src, duration_sec in zip(audio_files, durations):
        meta = tg_meta.get(src, {})
        raw_title = (meta.get('title') or src.stem).strip()
        caption = meta.get('caption', '')
        speaker, clean_title = split_speaker_and_title(raw_title, src.stem)
        if meta.get('speaker'):
            speaker = normalize_speaker_name(meta['speaker'])

        override_id = manual_overrides.get(src.name) or manual_overrides.get(str(src.relative_to(input_dir)))
        if override_id:
            match, score = {'youtube_id': override_id, 'title': clean_title, 'series_id': ''}, 1.0
        else:
            match, score = best_catalog_match(clean_title, src.stem, caption, catalog)

        matched_yt_id = ''
        series_id = ''
        if match and score >= args.min_score:
            matched_yt_id = match['youtube_id']
            series_id = match.get('series_id', '')
            if matched_yt_id in used_ids:
                matched_yt_id = ''
                score = 0.0
            else:
                used_ids.add(matched_yt_id)

        if not matched_yt_id and not args.include_unmatched:
            unmatched.append({
                'file': str(src.relative_to(input_dir)),
                'detected_title': clean_title,
                'detected_speaker': speaker,
                'date': meta.get('date', ''),
                'best_guess_id': match['youtube_id'] if match else '',
                'best_guess_title': match.get('title', '') if match else '',
                'score': round(score, 3),
            })
            if args.dry_run:
                continue
            print(f'[skip] {src.name} (best score {score:.2f}; see unmatched_report.json)')
            continue

        base_slug = matched_yt_id or f'sermon_{hashlib.sha1(src.name.encode()).hexdigest()[:10]}'
        slug = base_slug
        if slug in used_slugs:
            slug = f'{base_slug}_{hashlib.sha1(str(src).encode()).hexdigest()[:6]}'
        used_slugs.add(slug)

        work_items.append({
            'src': src,
            'slug': slug,
            'youtube_id': matched_yt_id,
            'title': (match.get('title') if matched_yt_id and match else None) or clean_title,
            'speaker': speaker,
            'series_id': series_id,
            'date': meta.get('date', ''),
            'duration_sec': duration_sec,
        })

    output_dir.mkdir(parents=True, exist_ok=True)
    report_path = output_dir / 'unmatched_report.json'
    report_path.write_text(json.dumps(unmatched, indent=2), encoding='utf-8')
    if skipped_missing:
        missing_path = output_dir / 'telegram_missing_report.json'
        missing_path.write_text(json.dumps(skipped_missing, indent=2), encoding='utf-8')

    total_sec = sum(item['duration_sec'] for item in work_items)
    est_saver_mb = total_sec * saver_kbps / 8.0 / 1024.0 * 1.03
    est_high_mb = total_sec * 64.0 / 8.0 / 1024.0 * 1.02
    matched_count = sum(1 for item in work_items if item['youtube_id'])

    if args.dry_run:
        print('\n--- Dry Run Summary ---')
        print(f'Catalog items included : {len(work_items)} ({matched_count} matched to YouTube IDs)')
        print(f'Unmatched skipped      : {len(unmatched)}')
        print(f'Total audio duration   : {total_sec / 3600.0:.1f} hours')
        print(f'Est. {saver_bitrate} Data Saver .m4a : {est_saver_mb:.1f} MB ({est_saver_mb / 1024.0:.2f} GB)')
        if not args.saver_only:
            print(f'Est. 64k Standard .mp3   : {est_high_mb:.1f} MB ({est_high_mb / 1024.0:.2f} GB)')
        return 0

    audio_out_dir = output_dir / 'audio'
    audio_out_dir.mkdir(parents=True, exist_ok=True)
    max_bytes = int(args.max_size_mb * 1024 * 1024) if args.max_size_mb > 0 else 0

    def process_item(item: Dict[str, Any], index: int, total: int) -> Tuple[Dict[str, Any], int]:
        src: Path = item['src']
        slug: str = item['slug']
        if args.no_transcode:
            ext = src.suffix.lower()
            high_rel = f'audio/{slug}{ext}'
            high_dst = output_dir / high_rel
            if not high_dst.exists():
                shutil.copy2(src, high_dst)
            saver_rel = high_rel
            saver_bytes = high_dst.stat().st_size
            high_bytes = saver_bytes
            added_bytes = high_bytes
        else:
            saver_rel = f'audio/{slug}_{saver_bitrate}.m4a'
            saver_dst = output_dir / saver_rel
            if not saver_dst.exists():
                print(f'[{index}/{total}] Compressing {saver_bitrate} Data Saver -> {saver_rel}')
                transcode_audio(src, saver_dst, codec='aac', bitrate=saver_bitrate, mono=True)
            saver_bytes = saver_dst.stat().st_size
            max_file_bytes = int(args.max_file_mb * 1024 * 1024) if args.max_file_mb > 0 else 0
            if max_file_bytes > 0 and saver_bytes > max_file_bytes and saver_kbps > 20:
                print(f'  [size cap] {saver_rel} was {saver_bytes / 1024 / 1024:.1f} MB > {args.max_file_mb:.0f} MB, downshifting to 20k')
                transcode_audio(src, saver_dst, codec='aac', bitrate='20k', mono=True)
                saver_bytes = saver_dst.stat().st_size

            if args.saver_only:
                high_rel = saver_rel
                high_bytes = saver_bytes
                added_bytes = saver_bytes
            else:
                high_rel = f'audio/{slug}_64k.mp3'
                high_dst = output_dir / high_rel
                if not high_dst.exists():
                    print(f'[{index}/{total}] Compressing 64k Standard   -> {high_rel}')
                    transcode_audio(src, high_dst, codec='mp3', bitrate='64k', mono=True)
                high_bytes = high_dst.stat().st_size
                added_bytes = saver_bytes + high_bytes

        entry: Dict[str, Any] = {
            'youtube_id': item['youtube_id'],
            'title': item['title'],
            'speaker': item['speaker'],
            'audio_url': high_rel,
            'data_saver_url': saver_rel,
            'standard_bytes': saver_bytes,
            'high_bytes': high_bytes,
            'duration_seconds': item['duration_sec'],
        }
        if item['series_id']:
            entry['series_id'] = item['series_id']
        if item['date']:
            entry['date'] = item['date']
        return entry, added_bytes

    manifest_items: List[Dict[str, Any]] = []
    cumulative_bytes = 0
    total_work = len(work_items)

    if max_bytes > 0:
        # Process in small batches sequentially by recency so max_size_mb stays strictly respected.
        batch_size = min(jobs, 4)
        stopped = False
        for start in range(0, total_work, batch_size):
            batch = work_items[start:start + batch_size]
            with ThreadPoolExecutor(max_workers=len(batch)) as pool:
                futures = [
                    pool.submit(process_item, it, start + offset + 1, total_work)
                    for offset, it in enumerate(batch)
                ]
                results = [f.result() for f in futures]
            for entry, added_bytes in results:
                if stopped or (cumulative_bytes > 0 and cumulative_bytes + added_bytes > max_bytes):
                    for rel in {entry['data_saver_url'], entry['audio_url']}:
                        fp = output_dir / rel
                        if fp.exists():
                            fp.unlink()
                    stopped = True
                    continue
                cumulative_bytes += added_bytes
                manifest_items.append(entry)
            if stopped:
                print(f'Reached --max-size-mb ceiling ({cumulative_bytes / 1024 / 1024:.1f} MB across {len(manifest_items)} newest sermons).')
                break
    else:
        with ThreadPoolExecutor(max_workers=jobs) as pool:
            futures = [
                pool.submit(process_item, it, idx + 1, total_work)
                for idx, it in enumerate(work_items)
            ]
            for f in futures:
                entry, added_bytes = f.result()
                cumulative_bytes += added_bytes
                manifest_items.append(entry)

    manifest_obj: Dict[str, Any] = {
        'generated_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
        'count': len(manifest_items),
        'items': manifest_items,
    }
    if args.base_url.strip():
        base = args.base_url.strip()
        manifest_obj['base_url'] = base if base.endswith('/') else base + '/'

    manifest_path = output_dir / 'audio_index.json'
    manifest_path.write_text(json.dumps(manifest_obj, indent=2), encoding='utf-8')

    print(
        f'\nPrepared {len(manifest_items)} sermon entries ({cumulative_bytes / 1024 / 1024:.1f} MB total) -> {manifest_path}'
    )
    if unmatched:
        print(f'Saved {len(unmatched)} unmatched files to {report_path} (add overrides via --manual-matches or rerun with --include-unmatched).')

    if args.upload_to != 'none':
        _upload_manifest_assets(args.upload_to, output_dir, manifest_path, manifest_items)

    return 0


if __name__ == '__main__':
    raise SystemExit(main())
