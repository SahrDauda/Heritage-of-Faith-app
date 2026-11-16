import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prepare_audio_catalog as p


class PrepareAudioCatalogTests(unittest.TestCase):
    def test_split_speaker_and_smart_title_case(self) -> None:
        spk, title = p.split_speaker_and_title("Rev'd Peter Alabi – Effectual Prayer I")
        self.assertEqual(spk, 'Rev. Peter Alabi')
        self.assertEqual(title, 'Effectual Prayer I')

        spk2, title2 = p.split_speaker_and_title('REV. PETER ALABI – RELYING ON THE NAME OF JESUS')
        self.assertEqual(spk2, 'Rev. Peter Alabi')
        self.assertEqual(title2, 'Relying on the Name of Jesus')

        spk3, title3 = p.split_speaker_and_title('Dr. Morakinyo Olumodimu – LIFTED FOR PRAISE')
        self.assertEqual(spk3, 'Dr. Morakinyo Olumodimu')
        self.assertEqual(title3, 'Lifted for Praise')

        spk4, title4 = p.split_speaker_and_title('100_HOF Mid Week RECAP 3 Pastor Funlola Alabi')
        self.assertEqual(spk4, 'Pastor Funlola Alabi')
        self.assertEqual(title4, 'HOF Mid Week RECAP 3')

    def test_recursive_html_parsing_dates_and_dedupe(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            e1 = root / 'ChatExport_Heritage of Faith'
            e2 = root / 'ChatExport_Heritage of Faith_2'
            (e1 / 'files').mkdir(parents=True)
            (e2 / 'files').mkdir(parents=True)

            f1_a = e1 / 'files' / '6_Effectual_Prayer.mp3'
            f2_a = e2 / 'files' / '6_Effectual_Prayer.mp3'
            f2_b = e2 / 'files' / '1857_RELYING.mp3'
            f1_a.write_bytes(b'abc')
            f2_a.write_bytes(b'abc')
            f2_b.write_bytes(b'abcdef')

            html_common = """
            <div class="message default" id="message6">
              <div class="body">
                <div class="pull_right date details" title="29 January 2021, 17:10:46">17:10</div>
                <a class="media media_audio_file" href="files/6_Effectual_Prayer.mp3">
                  <div class="title bold">Rev'd Peter Alabi – Effectual Prayer I</div>
                </a>
              </div>
            </div>
            """
            (e1 / 'messages.html').write_text(html_common, encoding='utf-8')
            (e2 / 'messages.html').write_text(
                html_common
                + """
            <div class="message default" id="message1857">
              <div class="body">
                <div class="pull_right date details" title="05.10.2026 10:00:00">10:00</div>
                <a class="media media_audio_file" href="files/1857_RELYING.mp3">
                  <div class="title bold">REV. PETER ALABI – RELYING ON THE NAME OF JESUS</div>
                </a>
              </div>
            </div>
            <div class="message default" id="message1900">
              <div class="body">
                <div class="pull_right date details" title="30 October 2026, 12:00:00">12:00</div>
                <div class="media_audio_file">
                  <div class="title bold">REV. PETER ALABI – THE BOOK OF EPHESIANS PART 21</div>
                  <div class="status details">205.4 MB</div>
                </div>
              </div>
            </div>
            """,
                encoding='utf-8',
            )

            meta, skipped = p.parse_telegram_exports(root)
            self.assertEqual(meta[f2_a.resolve()]['date'], '2021-01-29')
            self.assertEqual(meta[f2_b.resolve()]['date'], '2026-10-05')
            self.assertEqual(len(skipped), 1)
            self.assertEqual(skipped[0]['size_label'], '205.4 MB')
            self.assertEqual(skipped[0]['date'], '2026-10-30')

            raw = sorted(x.resolve() for x in root.rglob('*.mp3'))
            unique, dups = p.deduplicate_audio_files(raw, meta)
            self.assertEqual(dups, 1)
            self.assertEqual(len(unique), 2)
            # Newest-first sorting places 2026-10-05 before 2021-01-29
            self.assertEqual(unique[0].name, '1857_RELYING.mp3')

    def test_roman_numeral_part_matching(self) -> None:
        self.assertEqual(p.extract_part_number('The Life of God III'), 3)
        self.assertEqual(p.extract_part_number('The Book of Ephesians — Part 14'), 14)

    def test_match_handles_youtube_suffixes_and_blocks_false_part_overlap(self) -> None:
        catalog = [
            {
                'youtube_id': 'vis12345678',
                'title': 'Visible Enlargement - Day 3 Morning - HCM 2026 | Rev Peter Alabi',
                'series_id': 'series_hcm26',
            },
            {
                'youtube_id': 'eph61234567',
                'title': 'The Book of Ephesians — Part 6',
                'series_id': 'series_eph',
            },
        ]
        m1, s1 = p.best_catalog_match('Visible Enlargement', 'Visible_Enlargement.mp3', '', catalog)
        self.assertIsNotNone(m1)
        self.assertEqual(m1['youtube_id'], 'vis12345678')
        self.assertGreaterEqual(s1, 0.99)

        m2, s2 = p.best_catalog_match('The Witness of God - Part 6', 'Witness_6.mp3', '', catalog)
        self.assertLess(s2, 0.58)
        _ = m2


if __name__ == '__main__':
    unittest.main()

