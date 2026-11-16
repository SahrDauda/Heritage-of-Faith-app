import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from publish_announcements import validate_payload
from sync_telegram_devotionals import parse_export_devotionals


class TelegramDevotionalsSyncTests(unittest.TestCase):
    def test_validate_example_payload(self) -> None:
        example_path = Path(__file__).resolve().parent / 'announcements.example.json'
        payload = validate_payload(example_path)
        self.assertTrue(len(payload['announcements']) >= 1)
        self.assertEqual(payload['announcements'][0]['action_type'], 'devotional')

    def test_parse_desktop_export_devotionals(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            export_dir = Path(tmp)
            photos_dir = export_dir / 'photos'
            photos_dir.mkdir(parents=True)
            img = photos_dir / 'day17.jpg'
            img.write_bytes(b'fake-jpg')

            result_json = {
                'messages': [
                    {
                        'id': 501,
                        'type': 'message',
                        'date': '2026-11-17T06:00:00',
                        'photo': 'photos/day17.jpg',
                        'text': (
                            '40 DAYS OF TRANSFORMATION DEVOTIONAL\n'
                            'DAY 17\n'
                            'FULLY PERSUADED — SALVATION 2\n'
                            'Romans 4:21 KJV\n'
                            'Believers must stand firm in what Christ has finished.\n\n'
                            'PRAYER\n'
                            'Thank You Father for eternal life in Christ.'
                        ),
                    },
                    {
                        'id': 500,
                        'type': 'message',
                        'date': '2026-11-16T18:00:00',
                        'text': 'Audio recording uploaded.',
                    },
                ]
            }
            (export_dir / 'result.json').write_text(
                json.dumps(result_json), encoding='utf-8'
            )

            items = parse_export_devotionals(
                export_dir=export_dir,
                channel='hofchurchng',
                base_url='https://cdn.example.com/hof-audio',
                upload_to='none',
                max_items=5,
                include_all_photos=False,
            )

            self.assertEqual(len(items), 1)
            item = items[0]
            self.assertEqual(item['id'], 'tg_devotional_501')
            self.assertEqual(item['eyebrow'], '40 DOT DEVOTIONAL • DAY 17')
            self.assertEqual(item['title'], 'FULLY PERSUADED — SALVATION 2')
            self.assertEqual(item['scripture_ref'], 'Romans 4:21 KJV')
            self.assertIn('eternal life', item['prayer'])
            self.assertEqual(
                item['image_url'],
                'https://cdn.example.com/hof-audio/devotionals/devotional_501.jpg',
            )
            self.assertEqual(item['source_url'], 'https://t.me/hofchurchng/501')

    def test_parse_html_export_with_generic_caption(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            export_dir = Path(tmp)
            photos_dir = export_dir / 'photos'
            photos_dir.mkdir(parents=True)
            img = photos_dir / 'photo_1914_0.jpg'
            img.write_bytes(b'fake-jpg')

            html_doc = '''<!DOCTYPE html><html><body>
<div class="message default clearfix" id="message1914">
  <div class="body">
    <div class="pull_right date details" title="13 November 2026, 04:00:38">04:00</div>
    <div class="media_wrap clearfix">
      <a class="photo_wrap clearfix pull_left" href="photos/photo_1914_0.jpg"></a>
    </div>
    <div class="text">Hello Sir/Ma<br>Be blessed by today&#39;s devotional.</div>
  </div>
</div>
</body></html>'''
            (export_dir / 'messages.html').write_text(html_doc, encoding='utf-8')

            items = parse_export_devotionals(
                export_dir=export_dir,
                channel='hofchurchng',
                base_url='https://cdn.example.com/hof-audio',
                upload_to='none',
                max_items=5,
                include_all_photos=False,
            )

            self.assertEqual(len(items), 1)
            item = items[0]
            self.assertEqual(item['eyebrow'], '40 DOT DEVOTIONAL • DAY 13')
            self.assertEqual(item['title'], '40 DOT Day 13 Devotional (Nov 13, 2026)')
            self.assertEqual(item['action_type'], 'devotional')
            self.assertEqual(
                item['image_url'],
                'https://cdn.example.com/hof-audio/devotionals/devotional_1914.jpg',
            )


if __name__ == '__main__':
    unittest.main()
