# HOF Audio Pipeline

Batch prepare, compress, match, index, and publish sermon MP3/M4A files for the Heritage of Faith Church mobile app without locking the app to any single hosting vendor.

---

## 1. Export Master Audios From Telegram (`t.me/hofchurchng`)

1. Open **Telegram Desktop** on your Mac and navigate to [`t.me/hofchurchng`](https://t.me/hofchurchng).
2. Click the three-dot menu (`⋮`) → **Export chat history**.
3. Check **Voice messages** and **Audio files** (or uncheck Photos/Videos to keep the export fast) and select **JSON** or **HTML** format.
4. Save to a folder, e.g. `~/Downloads/hof_telegram_export`.

*(Using Telegram Desktop avoids Telegram Bot API's 20 MB download cap and keeps the church's original MP3 recordings intact.)*

---

## 2. Compress, Match & Build `audio_index.json`

From the repository root (`/Users/lithinknasani/Documents/GitHub/hofapp`):

```bash
python3 tools/audio_pipeline/prepare_audio_catalog.py \
  --input-dir ~/Downloads/hof_telegram_export \
  --output-dir build/audio_dist \
  --fetch-playlists \
  --base-url "https://YOUR_HOST_URL_HERE/"
```

Useful flags:
- `--saver-only` — generates only the compact **32 kbps mono `.m4a`** (`~14 MB/hr`), allowing **~60–70 hours** inside Supabase's 1 GB zero-card free tier.
- `--include-unmatched` — keeps sermons whose titles didn't match a YouTube playlist video so they still appear in the app.
- `--manual-matches matches.json` — optional JSON `{"filename.mp3": "YOUTUBE_ID"}` for entries flagged in `build/audio_dist/unmatched_report.json`.

---

## 3A. Zero-Card Demo Hosting (Supabase Free Tier)

1. Create a free Supabase project (no credit card needed) and create a **Public** storage bucket named `hof-audio`.
2. Export your credentials and upload directly:
   ```bash
   export SUPABASE_URL="https://YOUR_PROJECT.supabase.co"
   export SUPABASE_SERVICE_KEY="YOUR_SERVICE_ROLE_KEY"
   export SUPABASE_BUCKET="hof-audio"

   python3 tools/audio_pipeline/prepare_audio_catalog.py \
     --input-dir ~/Downloads/hof_telegram_export \
     --output-dir build/audio_dist \
     --fetch-playlists \
     --saver-only \
     --base-url "$SUPABASE_URL/storage/v1/object/public/$SUPABASE_BUCKET/" \
     --upload-to supabase
   ```
3. Your manifest URL is:
   `https://YOUR_PROJECT.supabase.co/storage/v1/object/public/hof-audio/audio_index.json`

---

## 3B. Full Library Hosting (Cloudflare R2 — 10 GB Free, \$0 Egress)

1. Create a Cloudflare R2 bucket named `hof-audio` and an R2 API token with Object Read & Write permissions.
2. Deploy `worker_upload_portal.js` using `wrangler.toml.example` (`https://hof-audio-cdn.<subdomain>.workers.dev`).
3. Batch upload initial archive:
   ```bash
   export R2_ACCOUNT_ID="YOUR_ACCOUNT_ID"
   export R2_BUCKET="hof-audio"
   export R2_ACCESS_KEY_ID="YOUR_KEY"
   export R2_SECRET_ACCESS_KEY="YOUR_SECRET"

   python3 tools/audio_pipeline/prepare_audio_catalog.py \
     --input-dir ~/Downloads/hof_telegram_export \
     --output-dir build/audio_dist \
     --fetch-playlists \
     --base-url "https://hof-audio-cdn.YOUR_SUBDOMAIN.workers.dev/" \
     --upload-to r2
   ```
4. Share `https://hof-audio-cdn.YOUR_SUBDOMAIN.workers.dev/upload` + your `UPLOAD_PASSCODE` with the HOF media team so they can publish new Sunday/Wednesday audios from any browser in 10 seconds.

---

## 4. Point the Flutter App at Your Manifest

Either set `AppEndpoints.audioIndexUrl` defaultValue in `lib/core/constants/app_endpoints.dart`, or pass it cleanly at build time:

```bash
flutter build apk --split-per-abi \
  --dart-define=HOF_AUDIO_INDEX_URL=https://YOUR_HOST/audio_index.json
```

---

## 5. Sync Telegram Devotionals & Home Announcements (`announcements.json`)

You can sync daily devotionals posted in `@hofchurchng` (or publish custom Home screen spotlights) remotely without releasing a new app version:

```bash
# Option A: Auto-sync from @hofchurchng via a Telegram Bot admin
python3 tools/audio_pipeline/sync_telegram_devotionals.py \
  --bot-token "$TELEGRAM_BOT_TOKEN" \
  --upload-to supabase

# Option B: Sync from a Telegram Desktop export folder
python3 tools/audio_pipeline/sync_telegram_devotionals.py \
  --export-dir ~/Downloads/hof_telegram_export \
  --upload-to supabase

# Option C: Publish a manually curated announcements/devotionals JSON
python3 tools/audio_pipeline/publish_announcements.py \
  --file tools/audio_pipeline/announcements.example.json \
  --upload-to supabase
```

Supported fields per item:
- `id`, `eyebrow`, `title`, `body`
- Devotional fields: `scripture_ref`, `scripture_text`, `full_text`, `prayer`, `footer_note`, `image_url`, `source_url`
- `icon`: `book`, `radio`, `headphones`, `calendar`, `video`, `heart`, `map_pin`, `megaphone`
- `tone`: `brand`, `warm`, `neutral`
- `action_label`, `action_type` (`devotional`, `live_service`, `series`, `messages`, `connect`, `read`, `give`, `testimony`, `external_url`, `none`), `action_target`, `action_url`
- `starts_at`, `expires_at` (ISO-8601 window so expired notices automatically clear)
- `priority` (integer descending), `dismissible` (boolean)
- Optional root key `"include_defaults": true` to append the app's dynamic weekly spotlights after custom notices.


