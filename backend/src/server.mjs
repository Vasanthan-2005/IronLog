import crypto from 'node:crypto';
import http from 'node:http';
import { pathToFileURL } from 'node:url';
import { analyzeFoodPhotoWithGemini } from './vision_analyzer.mjs';
import { searchOnlineNutritionFoods } from './nutrition_reference.mjs';

const DEFAULT_MAX_IMAGE_BYTES = 6 * 1024 * 1024;
const ALLOWED_MIME_TYPES = new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp']);
const IDEMPOTENCY_TTL_MS = 10 * 60 * 1000;

function readJsonBody(req, maxBytes = 9 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        const err = new Error('Payload exceeds maximum upload limit.');
        err.statusCode = 413;
        err.code = 'PAYLOAD_TOO_LARGE';
        reject(err);
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        const text = Buffer.concat(chunks).toString('utf8');
        resolve(text.trim() ? JSON.parse(text) : {});
      } catch {
        const err = new Error('Malformed JSON request body.');
        err.statusCode = 400;
        err.code = 'INVALID_JSON';
        reject(err);
      }
    });
    req.on('error', reject);
  });
}

function sendJson(res, statusCode, body, corsOrigin = '*') {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'Access-Control-Allow-Origin': corsOrigin,
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, X-Ironlog-Client-Token',
  });
  res.end(JSON.stringify(body));
}

/**
 * Creates the secure IRONLOG Nutrition HTTP backend app.
 * API keys are read exclusively server-side and never returned to callers.
 */
export function createNutritionBackendServer({
  analyzeFn = analyzeFoodPhotoWithGemini,
  searchFn = searchOnlineNutritionFoods,
  clientAppToken = process.env.CLIENT_APP_TOKEN || '',
  allowedOrigins = process.env.ALLOWED_ORIGINS || '*',
  maxImageBytes = DEFAULT_MAX_IMAGE_BYTES,
} = {}) {
  /** @type {Map<string, { expiresAt: number, promise: Promise<object> }>} */
  const idempotencyCache = new Map();

  function pruneExpiredCache() {
    const now = Date.now();
    for (const [key, entry] of idempotencyCache.entries()) {
      if (entry.expiresAt <= now) {
        idempotencyCache.delete(key);
      }
    }
  }

  return http.createServer(async (req, res) => {
    try {
      const origin = allowedOrigins === '*' ? '*' : allowedOrigins.split(',')[0].trim();
      if (req.method === 'OPTIONS') {
        res.writeHead(204, {
          'Access-Control-Allow-Origin': origin,
          'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type, X-Ironlog-Client-Token',
        });
        res.end();
        return;
      }

      if (clientAppToken) {
        const headerToken = req.headers['x-ironlog-client-token'];
        if (headerToken !== clientAppToken) {
          sendJson(res, 401, { error: 'Unauthorized client request.' }, origin);
          return;
        }
      }

      const url = new URL(req.url || '/', 'http://localhost');

      if (req.method === 'GET' && url.pathname === '/health') {
        sendJson(
          res,
          200,
          {
            status: 'ok',
            service: 'ironlog-nutrition-backend',
            visionConfigured: Boolean(
              process.env.GEMINI_API_KEY &&
              process.env.GEMINI_API_KEY !== 'your_gemini_api_key_here',
            ),
            usdaConfigured: Boolean(
              process.env.USDA_API_KEY &&
              process.env.USDA_API_KEY !== 'your_usda_api_key_here',
            ),
          },
          origin,
        );
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/nutrition/foods/search') {
        const q = (url.searchParams.get('q') || '').trim();
        if (!q || q.length > 100) {
          sendJson(res, 400, { error: 'Query parameter "q" (1..100 chars) is required.' }, origin);
          return;
        }
        const results = await searchFn(q);
        sendJson(res, 200, results, origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/nutrition/analyze-image') {
        const body = await readJsonBody(req);
        const imageBase64 = typeof body.imageBase64 === 'string' ? body.imageBase64.trim() : '';
        const mimeType = typeof body.mimeType === 'string'
          ? body.mimeType.toLowerCase().trim()
          : 'image/jpeg';
        const requestId = typeof body.requestId === 'string' && body.requestId.trim()
          ? body.requestId.trim().slice(0, 80)
          : crypto.randomUUID();
        const mealHint = typeof body.mealHint === 'string' ? body.mealHint.trim().slice(0, 40) : '';
        const contextNote = typeof body.contextNote === 'string'
          ? body.contextNote.trim().slice(0, 200)
          : '';

        if (!imageBase64) {
          sendJson(res, 400, { error: 'imageBase64 is required.' }, origin);
          return;
        }
        if (!ALLOWED_MIME_TYPES.has(mimeType)) {
          sendJson(
            res,
            400,
            { error: `Unsupported image mimeType "${mimeType}". Use image/jpeg, image/png, or image/webp.` },
            origin,
          );
          return;
        }

        const decodedBytes = Buffer.from(imageBase64, 'base64');
        if (decodedBytes.length === 0 || decodedBytes.length > maxImageBytes) {
          sendJson(
            res,
            400,
            { error: `Image must be non-empty and under ${Math.round(maxImageBytes / (1024 * 1024))} MB.` },
            origin,
          );
          return;
        }

        pruneExpiredCache();
        const imageDigest = crypto.createHash('sha256').update(decodedBytes).digest('hex');
        const dedupKey = `${requestId}::${imageDigest}`;

        let cached = idempotencyCache.get(dedupKey);
        if (!cached) {
          const promise = analyzeFn({
            imageBase64,
            mimeType: mimeType === 'image/jpg' ? 'image/jpeg' : mimeType,
            mealHint,
            contextNote,
            requestId,
          }).catch((err) => {
            idempotencyCache.delete(dedupKey);
            throw err;
          });
          cached = {
            expiresAt: Date.now() + IDEMPOTENCY_TTL_MS,
            promise,
          };
          idempotencyCache.set(dedupKey, cached);
        }

        const analysis = await cached.promise;
        sendJson(res, 200, analysis, origin);
        return;
      }

      sendJson(res, 404, { error: 'Endpoint not found.' }, origin);
    } catch (err) {
      const status = Number(err?.statusCode) || 500;
      const code = err?.code || 'INTERNAL_ERROR';
      sendJson(res, status, {
        error: err?.message || 'Internal server error.',
        code,
      });
    }
  });
}

const isEntrypoint =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isEntrypoint) {
  const port = Number(process.env.PORT || 8787);
  const host = process.env.HOST || '0.0.0.0';
  const server = createNutritionBackendServer();
  server.listen(port, host, () => {
    console.log(`IRONLOG Nutrition Backend listening on http://${host}:${port}`);
  });
}
