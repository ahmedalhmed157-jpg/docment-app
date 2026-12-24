/**
 * Docment OCR proxy for Cloudflare Workers (free tier).
 *
 * The browser never sees the Gemini key: it is stored as the Worker secret
 * GEMINI_API_KEY and injected here before forwarding to Google.
 *
 * Deploy from the project root:
 *   npx wrangler secret put GEMINI_API_KEY
 *   npx wrangler deploy
 *
 * Client request:
 *   POST /  { "model": "...", "contents": [...], "generationConfig": {...} }
 * Response: Gemini's original JSON body and status code.
 */

const GEMINI_ENDPOINT =
  'https://generativelanguage.googleapis.com/v1beta/models';
const DEFAULT_MODEL = 'gemini-flash-lite-latest';
const MODEL_PATTERN = /^[A-Za-z0-9._-]+$/;

function corsHeaders(request, env) {
  const origin = request.headers.get('Origin');
  const configured = (env.ALLOWED_ORIGIN || '').trim();

  let allowOrigin = '*';
  if (configured && configured !== '*') {
    allowOrigin = configured;
  } else if (origin) {
    allowOrigin = origin;
  }

  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'content-type',
    'Access-Control-Max-Age': '86400',
    Vary: 'Origin',
  };
}

function isLocalDevOrigin(origin) {
  return (
    origin.startsWith('http://localhost:') ||
    origin.startsWith('http://127.0.0.1:')
  );
}

function isOriginAllowed(request, env) {
  const configured = (env.ALLOWED_ORIGIN || '').trim();
  if (!configured || configured === '*') return true;

  // Native/mobile clients do not send Origin; only browsers are restricted.
  const origin = request.headers.get('Origin');
  if (!origin) return true;
  if (origin === configured) return true;
  return env.ALLOW_LOCAL_DEV === 'true' && isLocalDevOrigin(origin);
}

function json(body, status, headers = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      ...headers,
    },
  });
}

export default {
  async fetch(request, env) {
    const cors = corsHeaders(request, env);

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: cors });
    }

    if (!isOriginAllowed(request, env)) {
      return json({ error: 'origin_not_allowed' }, 403, cors);
    }

    if (request.method !== 'POST') {
      return json({ error: 'method_not_allowed' }, 405, {
        ...cors,
        Allow: 'POST',
      });
    }

    if (!env.GEMINI_API_KEY) {
      return json(
        {
          error: 'missing_server_key',
          message: 'Run: npx wrangler secret put GEMINI_API_KEY',
        },
        500,
        cors,
      );
    }

    let payload;
    try {
      payload = await request.json();
    } catch (_) {
      return json({ error: 'invalid_json' }, 400, cors);
    }

    const model =
      typeof payload?.model === 'string' && payload.model.trim().length > 0
        ? payload.model.trim()
        : DEFAULT_MODEL;

    if (!MODEL_PATTERN.test(model)) {
      return json({ error: 'invalid_model' }, 400, cors);
    }

    const contents = payload?.contents;
    if (!Array.isArray(contents) || contents.length === 0) {
      return json({ error: 'missing_contents' }, 400, cors);
    }

    const upstreamBody = {
      contents,
      generationConfig:
        payload?.generationConfig ?? {
          temperature: 0,
          responseMimeType: 'application/json',
        },
    };

    try {
      const upstream = await fetch(
        `${GEMINI_ENDPOINT}/${encodeURIComponent(model)}:generateContent`,
        {
          method: 'POST',
          headers: {
            'content-type': 'application/json',
            'x-goog-api-key': env.GEMINI_API_KEY,
          },
          body: JSON.stringify(upstreamBody),
        },
      );

      const body = await upstream.text();
      return new Response(body, {
        status: upstream.status,
        headers: {
          ...cors,
          'content-type':
            upstream.headers.get('content-type') ||
            'application/json; charset=utf-8',
        },
      });
    } catch (error) {
      return json(
        {
          error: 'upstream_failed',
          message: String(error?.message ?? error),
        },
        502,
        cors,
      );
    }
  },
};
