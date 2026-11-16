#!/usr/bin/env python3
"""Sync HOF Telegram devotionals to announcements.json (+ optional image upload).

Supports:
  1. Telegram Bot API (`--bot-token`), ideal for scheduled GitHub Actions or cron:
     Add your bot as an administrator on `@hofchurchng` and run:
       python3 tools/audio_pipeline/sync_telegram_devotionals.py \
         --bot-token "$TELEGRAM_BOT_TOKEN" \
         --upload-to supabase

  2. Telegram Desktop Export (`--export-dir`), supporting BOTH HTML exports
     (`messages.html`, `messages2.html`, ...) and JSON exports (`result.json`):
       python3 tools/audio_pipeline/sync_telegram_devotionals.py \
         --export-dir "assets/telegram/ChatExport_Heritage of Faith_2" \
         --upload-to supabase
"""

import argparse
import html as html_lib
import json
import os
import re
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Optional

from prepare_audio_catalog import upload_file

DEVOTIONAL_KEYWORDS = (
    'devotional',
    '40 days of transformation',
    '40 dot',
    'fully persuaded',
    '#devotional',
)

GENERIC_CAPTION_PATTERNS = (
    r'^hello\s+sir\s*/?\s*ma[!.,\s]*$',
    r'^be\s+blessed\s+by\s+today[\'\u2019]?s\s+devotional[.!\s]*$',
    r'^good\s+morning[!.,\s]*$',
    r'^today[\'\u2019]?s\s+devotional[.!\s]*$',
)

FORTY_DOT_2026_START = datetime(2026, 11, 1, tzinfo=timezone.utc).date()
FORTY_DOT_2026_END = datetime(2026, 12, 10, tzinfo=timezone.utc).date()

DAY_RE = re.compile(r'(?:^|\n)\s*day\s*(\d{1,3})\b', re.IGNORECASE)
PRAYER_RE = re.compile(
    r'(?:^|\n)\s*prayer\s*:?\s*\n+([\s\S]+?)(?=\n\s*(?:1st\s+nov|faith\s+factory|morning\b|$)|\Z)',
    re.IGNORECASE,
)
SCRIPTURE_LINE_RE = re.compile(
    r'^([1-3]?\s*[A-Za-z]+\s+\d+:\d+(?:[-–]\d+)?(?:\s*\(?[A-Z]{2,8}\)?)?)\s*$'
)
HTML_MSG_RE = re.compile(
    r'<div class="message default[^"]*" id="message(\d+)"[^>]*>([\s\S]*?)(?=<div class="message |\Z)'
)
HTML_DATE_RE = re.compile(r'class="pull_right date[^"]*"\s+title="([^"]+)"')
HTML_PHOTO_RE = re.compile(r'href="(photos/[^"]+)"')
HTML_TEXT_RE = re.compile(r'<div class="text">\s*([\s\S]*?)\s*</div>')


def extract_telegram_text(raw_text: Any) -> str:
    """Flattens Telegram's string or entity-list text/caption fields."""
    if isinstance(raw_text, str):
        return raw_text.strip()
    if isinstance(raw_text, list):
        parts: list[str] = []
        for chunk in raw_text:
            if isinstance(chunk, str):
                parts.append(chunk)
            elif isinstance(chunk, dict) and isinstance(chunk.get('text'), str):
                parts.append(chunk['text'])
        return ''.join(parts).strip()
    return ''


def _strip_html(raw_html: str) -> str:
    with_breaks = re.sub(r'<br\s*/?>', '\n', raw_html, flags=re.IGNORECASE)
    without_tags = re.sub(r'<[^>]+>', '', with_breaks)
    return html_lib.unescape(without_tags).strip()


def _parse_html_date(raw_date: str) -> datetime:
    cleaned = raw_date.strip()
    for fmt in (
        '%d %B %Y, %H:%M:%S',
        '%d.%m.%Y %H:%M:%S UTC%z',
        '%d.%m.%Y %H:%M:%S',
    ):
        try:
            dt = datetime.strptime(cleaned, fmt)
            return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
        except ValueError:
            continue
    return datetime.now(timezone.utc)


def _is_generic_caption(line: str) -> bool:
    return any(re.match(pat, line.strip(), re.IGNORECASE) for pat in GENERIC_CAPTION_PATTERNS)


def looks_like_devotional(
    text: str, *, include_all_photos: bool = False, has_photo: bool = False
) -> bool:
    lower = text.lower()
    if 'devotional' in lower and (has_photo or len(text) > 120):
        return True
    if any(kw in lower for kw in ('40 days of transformation', 'fully persuaded', '#devotional')):
        return True
    if DAY_RE.search(text) and ('prayer' in lower or has_photo):
        return True
    return bool(include_all_photos and has_photo)


def parse_devotional_fields(
    text: str, message_date: datetime, *, has_photo: bool = False
) -> dict[str, Any]:
    """Parses Day/Title/Scripture/Prayer or builds clean poster metadata."""
    lines = [ln.strip() for ln in text.splitlines()]
    meaningful = [ln for ln in lines if ln and not _is_generic_caption(ln)]

    msg_day = message_date.astimezone(timezone.utc).date()
    in_40_dot = FORTY_DOT_2026_START <= msg_day <= FORTY_DOT_2026_END
    inferred_day = (msg_day - FORTY_DOT_2026_START).days + 1 if in_40_dot else None

    day_match = DAY_RE.search('\n'.join(meaningful))
    if day_match:
        eyebrow = f'40 DOT DEVOTIONAL • DAY {day_match.group(1)}'
    elif inferred_day is not None:
        eyebrow = f'40 DOT DEVOTIONAL • DAY {inferred_day}'
    else:
        eyebrow = 'DEVOTIONAL • TELEGRAM'

    title = ''
    scripture_ref: Optional[str] = None
    body_start_idx = 0

    for idx, line in enumerate(meaningful):
        if re.match(
            r'^(heritage\s+of\s+faith|40\s+days.*|devotional|day\s*\d+)$',
            line,
            re.IGNORECASE,
        ):
            body_start_idx = idx + 1
            continue
        if not title:
            title = line
            body_start_idx = idx + 1
            continue
        if scripture_ref is None and SCRIPTURE_LINE_RE.match(line):
            scripture_ref = line
            body_start_idx = idx + 1
            break
        break

    remaining_text = '\n'.join(meaningful[body_start_idx:]).strip()
    prayer: Optional[str] = None
    prayer_match = PRAYER_RE.search(remaining_text)
    if prayer_match:
        prayer = prayer_match.group(1).strip()
        remaining_text = remaining_text[: prayer_match.start()].strip()

    full_text = remaining_text if remaining_text else None
    date_label = message_date.strftime('%b %d, %Y').replace(' 0', ' ')

    if not title:
        if inferred_day is not None:
            title = f'40 DOT Day {inferred_day} Devotional ({date_label})'
        else:
            title = f'Daily Devotional — {date_label}'

    if full_text:
        first_para = full_text.split('\n')[0].strip()
        summary = first_para if len(first_para) <= 180 else f'{first_para[:177].rstrip()}...'
    elif has_photo:
        summary = (
            f'Shared on Heritage of Faith Telegram ({date_label}). '
            'Tap Read Devotional to open the full flyer.'
        )
    else:
        summary = f'Shared on Heritage of Faith Telegram ({date_label}).'

    return {
        'eyebrow': eyebrow,
        'title': title,
        'summary': summary,
        'scripture_ref': scripture_ref,
        'full_text': full_text,
        'prayer': prayer,
    }


def build_devotional_announcement(
    *,
    message_id: int,
    channel: str,
    text: str,
    date: datetime,
    image_url: Optional[str] = None,
    priority: int = 100,
) -> dict[str, Any]:
    parsed = parse_devotional_fields(text, date, has_photo=bool(image_url))
    channel_slug = channel.lstrip('@').strip()
    source_url = (
        f'https://t.me/{channel_slug}/{message_id}'
        if message_id > 0
        else f'https://t.me/{channel_slug}'
    )
    can_open_reader = bool(parsed['full_text'] or image_url)
    entry: dict[str, Any] = {
        'id': f'tg_devotional_{message_id}',
        'eyebrow': parsed['eyebrow'],
        'title': parsed['title'],
        'body': parsed['summary'],
        'icon': 'book',
        'tone': 'brand',
        'action_label': 'Read Devotional' if can_open_reader else 'Open in Telegram',
        'action_type': 'devotional' if can_open_reader else 'external_url',
        'source_url': source_url,
        'action_url': source_url,
        'priority': priority,
        'date': date.astimezone(timezone.utc).isoformat(),
    }
    if parsed['scripture_ref']:
        entry['scripture_ref'] = parsed['scripture_ref']
    if parsed['full_text']:
        entry['full_text'] = parsed['full_text']
    if parsed['prayer']:
        entry['prayer'] = parsed['prayer']
    if image_url:
        entry['image_url'] = image_url
    return entry


def fetch_bot_devotionals(
    *,
    bot_token: str,
    channel: str,
    download_dir: Path,
    base_url: str,
    upload_to: str,
    max_items: int,
    include_all_photos: bool,
) -> list[dict[str, Any]]:
    api_base = f'https://api.telegram.org/bot{bot_token}'
    url = f'{api_base}/getUpdates?allowed_updates=' + urllib.parse.quote(
        '["channel_post","edited_channel_post"]'
    )
    with urllib.request.urlopen(url, timeout=30) as resp:
        data = json.loads(resp.read().decode('utf-8'))

    if not data.get('ok'):
        raise RuntimeError(f'Telegram getUpdates failed: {data}')

    target_username = channel.lstrip('@').strip().lower()
    posts_by_id: dict[int, dict[str, Any]] = {}
    for update in data.get('result', []):
        msg = update.get('channel_post') or update.get('edited_channel_post')
        if not isinstance(msg, dict):
            continue
        chat = msg.get('chat') or {}
        if str(chat.get('username', '')).lower() != target_username:
            continue
        msg_id = int(msg.get('message_id', 0))
        if msg_id > 0:
            posts_by_id[msg_id] = msg

    sorted_msgs = sorted(posts_by_id.values(), key=lambda m: m.get('date', 0), reverse=True)
    announcements: list[dict[str, Any]] = []
    download_dir.mkdir(parents=True, exist_ok=True)

    for msg in sorted_msgs:
        text = extract_telegram_text(msg.get('text') or msg.get('caption') or '')
        photos = msg.get('photo') or []
        has_photo = isinstance(photos, list) and len(photos) > 0
        if not looks_like_devotional(
            text, include_all_photos=include_all_photos, has_photo=has_photo
        ):
            continue

        msg_id = int(msg['message_id'])
        dt = datetime.fromtimestamp(int(msg.get('date', 0)), tz=timezone.utc)
        image_url: Optional[str] = None

        if has_photo:
            largest = max(photos, key=lambda p: (p.get('file_size') or 0, p.get('width') or 0))
            file_id = largest.get('file_id')
            if file_id:
                with urllib.request.urlopen(
                    f'{api_base}/getFile?file_id={urllib.parse.quote(file_id)}', timeout=30
                ) as f_resp:
                    file_meta = json.loads(f_resp.read().decode('utf-8'))
                file_path = (file_meta.get('result') or {}).get('file_path')
                if file_path:
                    ext = Path(file_path).suffix or '.jpg'
                    local_img = download_dir / f'devotional_{msg_id}{ext}'
                    with urllib.request.urlopen(
                        f'https://api.telegram.org/file/bot{bot_token}/{file_path}', timeout=60
                    ) as img_resp:
                        local_img.write_bytes(img_resp.read())
                    object_key = f'devotionals/{local_img.name}'
                    if upload_to != 'none':
                        upload_file(upload_to, local_img, object_key)
                    if base_url:
                        image_url = f"{base_url.rstrip('/')}/{object_key}"

        announcements.append(
            build_devotional_announcement(
                message_id=msg_id,
                channel=channel,
                text=text,
                date=dt,
                image_url=image_url,
                priority=120 - len(announcements),
            )
        )
        if len(announcements) >= max_items:
            break

    return announcements


def _iter_export_records(export_dir: Path) -> list[dict[str, Any]]:
    result_path = export_dir / 'result.json'
    records: list[dict[str, Any]] = []

    if result_path.exists():
        raw = json.loads(result_path.read_text(encoding='utf-8'))
        for msg in raw.get('messages') or []:
            if not isinstance(msg, dict) or msg.get('type') != 'message':
                continue
            date_str = str(msg.get('date') or '')
            dt = (
                datetime.fromisoformat(date_str).replace(tzinfo=timezone.utc)
                if date_str
                else datetime.now(timezone.utc)
            )
            photo_rel = msg.get('photo')
            records.append(
                {
                    'id': int(msg.get('id', 0)),
                    'date': dt,
                    'text': extract_telegram_text(msg.get('text') or ''),
                    'photo': photo_rel.strip() if isinstance(photo_rel, str) else '',
                }
            )
        return records

    html_files = sorted(export_dir.glob('messages*.html'))
    if not html_files:
        raise FileNotFoundError(
            f'Neither result.json nor messages*.html found in {export_dir}'
        )

    for html_path in html_files:
        raw_html = html_path.read_text(encoding='utf-8', errors='replace')
        for msg_id_str, block in HTML_MSG_RE.findall(raw_html):
            msg_id = int(msg_id_str)
            date_match = HTML_DATE_RE.search(block)
            dt = _parse_html_date(date_match.group(1)) if date_match else datetime.now(timezone.utc)
            photo_match = HTML_PHOTO_RE.search(block)
            text_match = HTML_TEXT_RE.search(block)
            text = _strip_html(text_match.group(1)) if text_match else ''
            records.append(
                {
                    'id': msg_id,
                    'date': dt,
                    'text': text,
                    'photo': photo_match.group(1) if photo_match else '',
                }
            )
    return records


def parse_export_devotionals(
    *,
    export_dir: Path,
    channel: str,
    base_url: str,
    upload_to: str,
    max_items: int,
    include_all_photos: bool,
) -> list[dict[str, Any]]:
    records = _iter_export_records(export_dir)
    devotional_msgs = [
        rec
        for rec in records
        if looks_like_devotional(
            rec['text'],
            include_all_photos=include_all_photos,
            has_photo=bool(rec['photo']),
        )
    ]

    devotional_msgs.sort(key=lambda item: (item['date'], item['id']), reverse=True)
    announcements: list[dict[str, Any]] = []

    for rec in devotional_msgs[:max_items]:
        msg_id = int(rec['id'])
        dt: datetime = rec['date']
        photo_rel: str = rec['photo']
        image_url: Optional[str] = None
        if photo_rel:
            local_img = export_dir / photo_rel
            if local_img.exists():
                ext = local_img.suffix or '.jpg'
                object_key = f'devotionals/devotional_{msg_id}{ext}'
                if upload_to != 'none':
                    upload_file(upload_to, local_img, object_key)
                if base_url:
                    image_url = f"{base_url.rstrip('/')}/{object_key}"

        announcements.append(
            build_devotional_announcement(
                message_id=msg_id,
                channel=channel,
                text=rec['text'],
                date=dt,
                image_url=image_url,
                priority=110 - len(announcements),
            )
        )

    return announcements


def main() -> int:
    parser = argparse.ArgumentParser(
        description='Sync HOF Telegram devotionals to announcements.json'
    )
    parser.add_argument(
        '--bot-token',
        default=os.environ.get('TELEGRAM_BOT_TOKEN', ''),
        help='Telegram Bot API token',
    )
    parser.add_argument(
        '--export-dir',
        type=Path,
        help='Telegram Desktop export directory containing result.json or messages.html',
    )
    parser.add_argument(
        '--seed-json',
        type=Path,
        help='Optional JSON seed file whose announcements are merged ahead of older export items',
    )
    parser.add_argument(
        '--channel',
        default='hofchurchng',
        help='Telegram channel username (default: hofchurchng)',
    )
    parser.add_argument(
        '--base-url',
        default='',
        help='Public base URL where uploaded devotional images live',
    )
    parser.add_argument(
        '--output',
        type=Path,
        default=Path('build/audio_dist/announcements.json'),
        help='Output announcements.json path',
    )
    parser.add_argument('--upload-to', choices=('none', 'supabase', 'r2'), default='none')
    parser.add_argument(
        '--max-items',
        type=int,
        default=13,
        help='Max recent devotionals to keep from export/bot (default: 13)',
    )
    parser.add_argument(
        '--include-all-photos',
        action='store_true',
        help='Also treat captioned/uncaptioned photo posts as devotionals',
    )
    args = parser.parse_args()

    supa_url = os.environ.get('SUPABASE_URL', '').rstrip('/')
    supa_bucket = os.environ.get('SUPABASE_BUCKET', 'hof-audio').strip()
    base_url = args.base_url.strip()
    if not base_url and args.upload_to == 'supabase' and supa_url:
        base_url = f'{supa_url}/storage/v1/object/public/{supa_bucket}'

    if args.export_dir:
        items = parse_export_devotionals(
            export_dir=args.export_dir,
            channel=args.channel,
            base_url=base_url,
            upload_to=args.upload_to,
            max_items=args.max_items,
            include_all_photos=args.include_all_photos,
        )
    elif args.bot_token:
        items = fetch_bot_devotionals(
            bot_token=args.bot_token,
            channel=args.channel,
            download_dir=args.output.parent / 'devotionals',
            base_url=base_url,
            upload_to=args.upload_to,
            max_items=args.max_items,
            include_all_photos=args.include_all_photos,
        )
    else:
        raise RuntimeError(
            'Provide either --bot-token (or TELEGRAM_BOT_TOKEN) or --export-dir.'
        )

    merged: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    if args.seed_json and args.seed_json.exists():
        seed_raw = json.loads(args.seed_json.read_text(encoding='utf-8'))
        seed_list = (
            seed_raw
            if isinstance(seed_raw, list)
            else (seed_raw.get('announcements') or [])
        )
        for seed_item in seed_list:
            if isinstance(seed_item, dict):
                sid = str(seed_item.get('id', '')).strip()
                if sid:
                    seen_ids.add(sid)
                merged.append(seed_item)

    for item in items:
        iid = str(item.get('id', '')).strip()
        if iid and iid in seen_ids:
            continue
        merged.append(item)

    payload = {
        'include_defaults': True,
        'announcements': merged,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, indent=2), encoding='utf-8')
    print(f'Wrote {len(merged)} Telegram devotional(s) to {args.output}.')

    if args.upload_to != 'none':
        upload_file(args.upload_to, args.output, 'announcements.json')
        print(f'Uploaded announcements.json to {args.upload_to}.')

    return 0


if __name__ == '__main__':
    raise SystemExit(main())
