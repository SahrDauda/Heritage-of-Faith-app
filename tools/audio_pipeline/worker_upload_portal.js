/**
 * Cloudflare Worker + R2 portal for Heritage of Faith Church audio catalog.
 *
 * Routes:
 *   GET  /audio_index.json -> serves manifest JSON from R2
 *   GET  /audio/*          -> serves MP3/M4A with HTTP Range support for instant seeking
 *   GET  /upload           -> simple passcode-protected upload page for HOF media team
 *   POST /api/upload       -> stores audio file(s) in R2 and updates audio_index.json
 *
 * Bindings (see wrangler.toml.example):
 *   - R2 bucket binding: AUDIO_BUCKET
 *   - Secret env var:    UPLOAD_PASSCODE
 */

function extractYoutubeId(raw) {
  if (!raw) return '';
  const trimmed = String(raw).trim();
  if (/^[A-Za-z0-9_-]{11}$/.test(trimmed)) return trimmed;
  const match = trimmed.match(
    /(?:youtu\.be\/|youtube\.com\/(?:watch\?.*v=|live\/|shorts\/|embed\/))([A-Za-z0-9_-]{11})/,
  );
  return match ? match[1] : '';
}

function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, HEAD, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Passcode',
  };
}

async function handleAudioGet(request, env, key) {
  const rangeHeader = request.headers.get('range');
  const object = await env.AUDIO_BUCKET.get(key, rangeHeader ? { range: request.headers } : undefined);
  if (!object) {
    return new Response('Not found', { status: 404, headers: corsHeaders() });
  }

  const headers = new Headers(corsHeaders());
  object.writeHttpMetadata(headers);
  headers.set('etag', object.httpEtag);
  headers.set('Accept-Ranges', 'bytes');
  headers.set('Cache-Control', key === 'audio_index.json' ? 'public, max-age=300' : 'public, max-age=31536000, immutable');

  if (!headers.has('Content-Type')) {
    if (key.endsWith('.json')) headers.set('Content-Type', 'application/json; charset=utf-8');
    else if (key.endsWith('.mp3')) headers.set('Content-Type', 'audio/mpeg');
    else if (key.endsWith('.m4a')) headers.set('Content-Type', 'audio/mp4');
  }

  if (rangeHeader && object.range) {
    const start = object.range.offset ?? 0;
    const length = object.range.length ?? object.size;
    const end = start + length - 1;
    headers.set('Content-Range', `bytes ${start}-${end}/${object.size}`);
    headers.set('Content-Length', String(length));
    return new Response(object.body, { status: 206, headers });
  }

  headers.set('Content-Length', String(object.size));
  return new Response(object.body, { status: 200, headers });
}

function renderUploadPage() {
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>HOF Audio Uploader</title>
  <style>
    body { margin: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; background: #FAF7F2; color: #1E1A16; }
    main { max-width: 560px; margin: 32px auto; padding: 24px; background: #FFFFFF; border: 1px solid #E6DFD3; border-radius: 12px; }
    h1 { margin: 0 0 6px; font-size: 22px; }
    p.sub { margin: 0 0 20px; color: #5C554B; font-size: 14px; line-height: 1.45; }
    label { display: block; font-size: 13px; font-weight: 600; margin: 14px 0 6px; color: #1E1A16; }
    input[type="text"], input[type="password"], input[type="number"], input[type="file"] {
      width: 100%; box-sizing: border-box; padding: 11px 12px; font-size: 15px;
      border: 1px solid #E6DFD3; border-radius: 10px; background: #FAF7F2; color: #1E1A16;
    }
    button {
      margin-top: 20px; width: 100%; padding: 14px; font-size: 15px; font-weight: 600;
      color: #FFFFFF; background: #1F4E9C; border: 0; border-radius: 12px; cursor: pointer;
    }
    button:disabled { opacity: 0.6; cursor: wait; }
    #status { margin-top: 16px; font-size: 14px; color: #15803D; white-space: pre-wrap; }
    #status.err { color: #B42318; }
  </style>
</head>
<body>
  <main>
    <h1>Heritage of Faith — Audio Uploader</h1>
    <p class="sub">Upload sermon audio and match it to its YouTube message link so members can listen in Data Saver mode or offline.</p>
    <form id="f">
      <label for="passcode">Media Team Passcode</label>
      <input id="passcode" name="passcode" type="password" required />

      <label for="youtubeUrl">YouTube Sermon Link or 11-char ID</label>
      <input id="youtubeUrl" name="youtubeUrl" type="text" placeholder="https://www.youtube.com/watch?v=..." required />

      <label for="title">Sermon Title</label>
      <input id="title" name="title" type="text" placeholder="The Book of Ephesians — Part 14" required />

      <label for="speaker">Minister</label>
      <input id="speaker" name="speaker" type="text" value="Rev. Peter Alabi" />

      <label for="highFile">Standard Audio File (.mp3 or .m4a)</label>
      <input id="highFile" name="highFile" type="file" accept="audio/*,.mp3,.m4a" required />

      <label for="saverFile">Optional Data-Saver File (32k .m4a/.mp3)</label>
      <input id="saverFile" name="saverFile" type="file" accept="audio/*,.mp3,.m4a" />

      <button type="submit" id="btn">Upload & Publish to App</button>
    </form>
    <div id="status"></div>
  </main>
  <script>
    const form = document.getElementById('f');
    const btn = document.getElementById('btn');
    const status = document.getElementById('status');
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      btn.disabled = true;
      status.className = '';
      status.textContent = 'Uploading to cloud storage...';
      try {
        const res = await fetch('/api/upload', { method: 'POST', body: new FormData(form) });
        const json = await res.json();
        if (!res.ok) throw new Error(json.error || 'Upload failed');
        status.textContent = 'Published! YouTube ID: ' + json.entry.youtube_id + '\\nTotal messages indexed: ' + json.count;
        form.reset();
        document.getElementById('speaker').value = 'Rev. Peter Alabi';
      } catch (err) {
        status.className = 'err';
        status.textContent = err.message;
      } finally {
        btn.disabled = false;
      }
    });
  </script>
</body>
</html>`;
}

async function handleUploadPost(request, env) {
  const form = await request.formData();
  const passcode = String(form.get('passcode') || '');
  if (!env.UPLOAD_PASSCODE || passcode !== env.UPLOAD_PASSCODE) {
    return Response.json({ error: 'Invalid passcode' }, { status: 401, headers: corsHeaders() });
  }

  const ytId = extractYoutubeId(form.get('youtubeUrl'));
  const title = String(form.get('title') || '').trim();
  const speaker = String(form.get('speaker') || 'Rev. Peter Alabi').trim();
  const highFile = form.get('highFile');
  const saverFile = form.get('saverFile');

  if (!ytId || !title || !(highFile instanceof File)) {
    return Response.json(
      { error: 'Please provide a valid YouTube link/ID, title, and audio file.' },
      { status: 400, headers: corsHeaders() },
    );
  }

  const highExt = highFile.name.toLowerCase().endsWith('.m4a') ? 'm4a' : 'mp3';
  const highKey = `audio/${ytId}.${highExt}`;
  await env.AUDIO_BUCKET.put(highKey, highFile.stream(), {
    httpMetadata: { contentType: highExt === 'mp3' ? 'audio/mpeg' : 'audio/mp4' },
  });

  let saverKey = highKey;
  let saverSize = highFile.size;
  if (saverFile instanceof File && saverFile.size > 0) {
    const saverExt = saverFile.name.toLowerCase().endsWith('.mp3') ? 'mp3' : 'm4a';
    saverKey = `audio/${ytId}_32k.${saverExt}`;
    saverSize = saverFile.size;
    await env.AUDIO_BUCKET.put(saverKey, saverFile.stream(), {
      httpMetadata: { contentType: saverExt === 'mp3' ? 'audio/mpeg' : 'audio/mp4' },
    });
  }

  let manifest = { generated_at: '', count: 0, items: [] };
  const existingObj = await env.AUDIO_BUCKET.get('audio_index.json');
  if (existingObj) {
    try {
      const parsed = JSON.parse(await existingObj.text());
      if (parsed && Array.isArray(parsed.items)) manifest = parsed;
    } catch (_) {}
  }

  const origin = new URL(request.url).origin;
  const entry = {
    youtube_id: ytId,
    title,
    speaker,
    audio_url: highKey,
    data_saver_url: saverKey,
    standard_bytes: saverSize,
    high_bytes: highFile.size,
  };

  manifest.base_url = `${origin}/`;
  manifest.generated_at = new Date().toISOString();
  manifest.items = [entry, ...manifest.items.filter((x) => x.youtube_id !== ytId)];
  manifest.count = manifest.items.length;

  await env.AUDIO_BUCKET.put('audio_index.json', JSON.stringify(manifest, null, 2), {
    httpMetadata: { contentType: 'application/json; charset=utf-8' },
  });

  return Response.json({ ok: true, count: manifest.count, entry }, { headers: corsHeaders() });
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    const key = url.pathname.replace(/^\/+/, '');

    if (request.method === 'GET' && key === 'upload') {
      return new Response(renderUploadPage(), {
        headers: { 'Content-Type': 'text/html; charset=utf-8' },
      });
    }
    if (request.method === 'POST' && key === 'api/upload') {
      return handleUploadPost(request, env);
    }
    if ((request.method === 'GET' || request.method === 'HEAD') &&
        (key === 'audio_index.json' || key.startsWith('audio/'))) {
      return handleAudioGet(request, env, key);
    }

    return new Response('HOF Audio CDN Ready', { status: 200, headers: corsHeaders() });
  },
};

