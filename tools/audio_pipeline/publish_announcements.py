#!/usr/bin/env python3
"""Validate and publish announcements.json to Supabase Storage or Cloudflare R2.

Examples:
  python3 tools/audio_pipeline/publish_announcements.py \
    --file tools/audio_pipeline/announcements.example.json \
    --upload-to supabase
"""

import argparse
import json
from datetime import datetime
from pathlib import Path

from prepare_audio_catalog import upload_file

VALID_ICONS = {
    'calendar',
    'radio',
    'headphones',
    'video',
    'book',
    'heart',
    'map_pin',
    'mappin',
    'megaphone',
}

VALID_ACTIONS = {
    'external_url',
    'externalurl',
    'live_service',
    'liveservice',
    'series',
    'messages',
    'connect',
    'read',
    'give',
    'testimony',
    'devotional',
    'devotionals',
    'none',
}

VALID_TONES = {'brand', 'warm', 'neutral'}


def _parse_iso(value: str, field: str, index: int) -> None:
    try:
        datetime.fromisoformat(value.replace('Z', '+00:00'))
    except ValueError as exc:
        raise ValueError(
            f'announcements[{index}].{field} must be ISO-8601 (got {value!r})'
        ) from exc


def validate_payload(path: Path) -> dict:
    raw = json.loads(path.read_text(encoding='utf-8'))
    if isinstance(raw, list):
        items = raw
    elif isinstance(raw, dict):
        items = raw.get('announcements') or raw.get('items') or raw.get('entries')
        if not isinstance(items, list):
            raise ValueError('JSON object must contain an "announcements" list.')
    else:
        raise ValueError('JSON root must be an object or array.')

    for idx, item in enumerate(items):
        if not isinstance(item, dict):
            raise ValueError(f'announcements[{idx}] must be an object.')
        title = str(item.get('title', '')).strip()
        body = str(item.get('body', '')).strip()
        if not title or not body:
            raise ValueError(f'announcements[{idx}] requires non-empty title and body.')

        icon = item.get('icon')
        if icon is not None and str(icon).strip().lower() not in VALID_ICONS:
            raise ValueError(f'announcements[{idx}].icon invalid: {icon!r}')

        action_type = item.get('action_type') or item.get('actionType')
        if action_type is not None and str(action_type).strip().lower() not in VALID_ACTIONS:
            raise ValueError(f'announcements[{idx}].action_type invalid: {action_type!r}')

        tone = item.get('tone')
        if tone is not None and str(tone).strip().lower() not in VALID_TONES:
            raise ValueError(f'announcements[{idx}].tone invalid: {tone!r}')

        for field in ('starts_at', 'startsAt', 'expires_at', 'expiresAt', 'date'):
            if field in item and item[field]:
                _parse_iso(str(item[field]), field, idx)

    return raw if isinstance(raw, dict) else {'announcements': items}


def main() -> int:
    parser = argparse.ArgumentParser(description='Validate and upload HOF announcements.json')
    parser.add_argument(
        '--file',
        type=Path,
        default=Path('tools/audio_pipeline/announcements.example.json'),
        help='Path to announcements JSON file',
    )
    parser.add_argument(
        '--object-key',
        default='announcements.json',
        help='Remote object key in the storage bucket (default: announcements.json)',
    )
    parser.add_argument(
        '--upload-to',
        choices=('none', 'supabase', 'r2'),
        default='none',
        help='Upload target after validation (default: validate only)',
    )
    args = parser.parse_args()

    payload = validate_payload(args.file)
    count = len(payload.get('announcements') or [])
    print(f'Validated {count} announcement(s) in {args.file}.')

    if args.upload_to != 'none':
        upload_file(args.upload_to, args.file, args.object_key)
        print(f'Uploaded {args.object_key} to {args.upload_to}.')

    return 0


if __name__ == '__main__':
    raise SystemExit(main())
