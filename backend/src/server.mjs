import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { analyzeFoodPhotoWithGemini } from './vision_analyzer.mjs';
import { searchOnlineNutritionFoods } from './nutrition_reference.mjs';
import { connectCloudStore, createInMemoryCloudStore } from './cloud_store.mjs';
import {
  buildGoogleOAuthUrl,
  exchangeGoogleAuthCode,
  extractBearerToken,
  signJwt,
  verifyAdminCredentials,
  verifyGoogleIdToken,
  verifyJwt,
} from './security.mjs';

/**
 * Loads backend/.env into process.env when launched directly with `node src/server.mjs`.
 * Does not override environment variables already set by the host/shell.
 */
export function loadLocalEnvFile() {
  const __dirname = path.dirname(fileURLToPath(import.meta.url));
  const envPath = path.resolve(__dirname, '../.env');
  if (!fs.existsSync(envPath)) return;
  const raw = fs.readFileSync(envPath, 'utf8');
  for (const rawLine of raw.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eqIdx = line.indexOf('=');
    if (eqIdx <= 0) continue;
    const key = line.slice(0, eqIdx).trim();
    let val = line.slice(eqIdx + 1).trim();
    if (
      (val.startsWith('"') && val.endsWith('"')) ||
      (val.startsWith("'") && val.endsWith("'"))
    ) {
      val = val.slice(1, -1);
    }
    if (!Object.prototype.hasOwnProperty.call(process.env, key) || process.env[key] === '') {
      process.env[key] = val;
    }
  }
}

const DEFAULT_MAX_IMAGE_BYTES = 6 * 1024 * 1024;
const ALLOWED_MIME_TYPES = new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp']);
const IDEMPOTENCY_TTL_MS = 10 * 60 * 1000;
const MAX_IDEMPOTENCY_ENTRIES = 200;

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

function resolveCorsOrigin(allowedOrigins, reqOrigin) {
  if (!allowedOrigins || allowedOrigins.trim() === '*') return '*';
  const list = allowedOrigins
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
  if (list.length === 0) return '*';
  if (reqOrigin && list.includes(reqOrigin)) return reqOrigin;
  return list[0];
}

function sendJson(res, statusCode, body, corsOrigin = '*') {
  const headers = {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'Access-Control-Allow-Origin': corsOrigin,
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Ironlog-Client-Token',
  };
  if (corsOrigin !== '*') {
    headers.Vary = 'Origin';
  }
  res.writeHead(statusCode, headers);
  res.end(JSON.stringify(body));
}

function sendHtml(res, statusCode, html) {
  res.writeHead(statusCode, {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  res.end(html);
}

function escapeHtml(str) {
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function sanitizeUser(user) {
  if (!user) return null;
  return {
    userId: user.userId,
    email: user.email,
    displayName: user.displayName,
    photoUrl: user.photoUrl || null,
    role: user.role || 'user',
    accountStatus: user.accountStatus || 'active',
    registeredAtMs: user.registeredAtMs,
    lastLoginAtMs: user.lastLoginAtMs,
    fitnessProfile: user.fitnessProfile || {},
    nutritionTargets: user.nutritionTargets || {},
    stats: user.stats || {},
  };
}

/**
 * Creates the unified IRONLOG HTTP backend (Nutrition AI, Google OAuth, Offline Sync, & Admin APIs).
 * Database credentials, OAuth secrets, and AI keys stay strictly server-side.
 */
export function createNutritionBackendServer({
  analyzeFn = analyzeFoodPhotoWithGemini,
  searchFn = searchOnlineNutritionFoods,
  cloudStore = createInMemoryCloudStore(),
  clientAppToken = process.env.CLIENT_APP_TOKEN || '',
  allowedOrigins = process.env.ALLOWED_ORIGINS || '*',
  maxImageBytes = DEFAULT_MAX_IMAGE_BYTES,
  jwtSecret = process.env.JWT_SECRET || '',
  adminJwtSecret = process.env.ADMIN_JWT_SECRET || '',
  googleClientId = process.env.GOOGLE_CLIENT_ID || '',
  googleClientSecret = process.env.GOOGLE_CLIENT_SECRET || '',
  googleRedirectUri = process.env.GOOGLE_REDIRECT_URI || '',
  adminEmail = process.env.ADMIN_EMAIL || '',
  adminPasswordHash = process.env.ADMIN_PASSWORD_HASH || '',
  adminPassword = process.env.ADMIN_PASSWORD || '',
  googleExchangeFn = exchangeGoogleAuthCode,
  googleVerifyIdTokenFn = verifyGoogleIdToken,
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

  function requireUserAuth(req) {
    const token = extractBearerToken(req);
    const payload = verifyJwt(token, jwtSecret);
    if (!payload || payload.role !== 'user' || !payload.sub) {
      const err = new Error('Authentication required or session expired.');
      err.statusCode = 401;
      err.code = 'UNAUTHORIZED';
      throw err;
    }
    return payload;
  }

  function requireAdminAuth(req) {
    const token = extractBearerToken(req);
    const payload = verifyJwt(token, adminJwtSecret);
    if (!payload || payload.role !== 'admin') {
      const err = new Error('Administrator authorization required.');
      err.statusCode = 403;
      err.code = 'FORBIDDEN';
      throw err;
    }
    return payload;
  }

  function issueUserSession(user, refreshToken, ttlSeconds = 3600) {
    const accessToken = signJwt(
      {
        sub: user.userId,
        email: user.email,
        role: 'user',
      },
      jwtSecret,
      ttlSeconds,
    );
    return {
      accessToken,
      refreshToken,
      expiresAtMs: Date.now() + ttlSeconds * 1000,
      user: sanitizeUser(user),
    };
  }

  return http.createServer(async (req, res) => {
    const origin = resolveCorsOrigin(allowedOrigins, req.headers.origin);
    try {
      if (req.method === 'OPTIONS') {
        const preflightHeaders = {
          'Access-Control-Allow-Origin': origin,
          'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Ironlog-Client-Token',
        };
        if (origin !== '*') preflightHeaders.Vary = 'Origin';
        res.writeHead(204, preflightHeaders);
        res.end();
        return;
      }

      const url = new URL(req.url || '/', 'http://localhost');
      const isPublicOrAdminRoute =
        url.pathname === '/health' ||
        url.pathname === '/' ||
        url.pathname === '/api/v1/auth/google/callback' ||
        url.pathname.startsWith('/api/v1/admin/');

      if (clientAppToken && !isPublicOrAdminRoute) {
        const headerToken = req.headers['x-ironlog-client-token'];
        if (headerToken !== clientAppToken) {
          sendJson(res, 401, { error: 'Unauthorized client request.' }, origin);
          return;
        }
      }

      if (req.method === 'GET' && url.pathname === '/') {
        sendJson(
          res,
          200,
          {
            status: 'ok',
            service: 'ironlog-nutrition-backend',
            endpoints: [
              '/health',
              '/api/v1/nutrition/analyze-image',
              '/api/v1/nutrition/foods/search',
              '/api/v1/auth/google/start',
              '/api/v1/auth/google/exchange',
              '/api/v1/auth/google/token',
              '/api/v1/auth/refresh',
              '/api/v1/auth/me',
              '/api/v1/sync/push',
              '/api/v1/sync/status',
              '/api/v1/admin/login',
              '/api/v1/admin/overview',
              '/api/v1/admin/users',
            ],
          },
          origin,
        );
        return;
      }

      if (req.method === 'GET' && url.pathname === '/health') {
        const visionConfigured = Boolean(
          process.env.GEMINI_API_KEY &&
          process.env.GEMINI_API_KEY !== 'your_gemini_api_key_here',
        );
        const usdaConfigured = Boolean(
          process.env.USDA_API_KEY &&
          process.env.USDA_API_KEY !== 'your_usda_api_key_here',
        );
        const googleOAuthConfigured = Boolean(
          googleClientId && !googleClientId.startsWith('your_'),
        );
        const adminAuthConfigured = Boolean(
          adminEmail && (adminPasswordHash || adminPassword) && adminJwtSecret,
        );
        sendJson(
          res,
          200,
          {
            status: 'ok',
            service: 'ironlog-nutrition-backend',
            visionConfigured,
            usdaConfigured,
            mongoConnected: cloudStore.isMongo,
            googleOAuthConfigured,
            adminAuthConfigured,
          },
          origin,
        );
        return;
      }

      // -----------------------------------------------------------------------
      // Google OAuth & Persistent User Session Endpoints
      // -----------------------------------------------------------------------
      if (req.method === 'POST' && url.pathname === '/api/v1/auth/google/start') {
        if (!googleClientId || googleClientId.startsWith('your_')) {
          sendJson(
            res,
            503,
            {
              error: 'Google OAuth is not configured on the backend server (GOOGLE_CLIENT_ID missing).',
              code: 'OAUTH_NOT_CONFIGURED',
            },
            origin,
          );
          return;
        }
        const body = await readJsonBody(req, 32 * 1024);
        const state = crypto.randomBytes(24).toString('base64url');
        const reqOrigin = req.headers.host ? `${req.headers['x-forwarded-proto'] || 'http'}://${req.headers.host}` : 'http://localhost:8787';
        const effectiveRedirect =
          (typeof body.redirectUri === 'string' && body.redirectUri.trim()) ||
          googleRedirectUri ||
          `${reqOrigin}/api/v1/auth/google/callback`;
        await cloudStore.saveOAuthState(state, {
          redirectUri: effectiveRedirect,
          appRedirectUri: typeof body.appRedirectUri === 'string' ? body.appRedirectUri.trim() : '',
          codeChallenge: typeof body.codeChallenge === 'string' ? body.codeChallenge.trim() : '',
        });
        const authUrl = buildGoogleOAuthUrl({
          clientId: googleClientId,
          redirectUri: effectiveRedirect,
          state,
          codeChallenge: typeof body.codeChallenge === 'string' ? body.codeChallenge.trim() : '',
        });
        sendJson(res, 200, { authUrl, state, redirectUri: effectiveRedirect }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/auth/google/callback') {
        const errParam = url.searchParams.get('error');
        const code = url.searchParams.get('code');
        const state = url.searchParams.get('state');
        const stateDoc = state ? await cloudStore.consumeOAuthState(state) : null;
        if (errParam || !code) {
          sendHtml(
            res,
            400,
            `<!doctype html><html><body style="font-family:system-ui;background:#0e1015;color:#fff;padding:32px"><h2>Google Sign-In Cancelled</h2><p>${escapeHtml(errParam || 'Missing authorization code.')}</p><p>You may close this window and return to IRONLOG.</p></body></html>`,
          );
          return;
        }
        if (stateDoc?.appRedirectUri) {
          const target = new URL(stateDoc.appRedirectUri);
          target.searchParams.set('code', code);
          if (state) target.searchParams.set('state', state);
          res.writeHead(302, { Location: target.toString() });
          res.end();
          return;
        }
        sendHtml(
          res,
          200,
          `<!doctype html><html><body style="font-family:system-ui;background:#0e1015;color:#f4f4f6;padding:32px;max-width:520px;margin:auto"><h2>Authorization Code Ready</h2><p>Copy this code back into IRONLOG to finish connecting your Google account:</p><pre style="background:#1c1f29;padding:12px;border-radius:8px;overflow:auto">${escapeHtml(code)}</pre></body></html>`,
        );
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/google/exchange') {
        if (!googleClientId || googleClientId.startsWith('your_')) {
          sendJson(
            res,
            503,
            { error: 'Google OAuth is not configured on this server.', code: 'OAUTH_NOT_CONFIGURED' },
            origin,
          );
          return;
        }
        const body = await readJsonBody(req, 32 * 1024);
        const code = typeof body.code === 'string' ? body.code.trim() : '';
        if (!code) {
          sendJson(res, 400, { error: 'Authorization code is required.' }, origin);
          return;
        }
        const redirectUri =
          (typeof body.redirectUri === 'string' && body.redirectUri.trim()) ||
          googleRedirectUri;
        const codeVerifier = typeof body.codeVerifier === 'string' ? body.codeVerifier.trim() : undefined;
        const { profile } = await googleExchangeFn({
          code,
          clientId: googleClientId,
          clientSecret: googleClientSecret,
          redirectUri,
          codeVerifier,
        });
        const user = await cloudStore.upsertGoogleUser(profile);
        const refreshToken = await cloudStore.issueRefreshToken(user.userId);
        sendJson(res, 200, issueUserSession(user, refreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/google/token') {
        const body = await readJsonBody(req, 32 * 1024);
        const idToken = typeof body.idToken === 'string' ? body.idToken.trim() : '';
        const profile = await googleVerifyIdTokenFn(idToken, googleClientId || undefined);
        const user = await cloudStore.upsertGoogleUser(profile);
        const refreshToken = await cloudStore.issueRefreshToken(user.userId);
        sendJson(res, 200, issueUserSession(user, refreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/refresh') {
        const body = await readJsonBody(req, 16 * 1024);
        const refreshToken = typeof body.refreshToken === 'string' ? body.refreshToken.trim() : '';
        const rotated = await cloudStore.rotateRefreshToken(refreshToken);
        if (!rotated) {
          sendJson(
            res,
            401,
            { error: 'Session expired. Please sign in with Google again.', code: 'REFRESH_EXPIRED' },
            origin,
          );
          return;
        }
        sendJson(res, 200, issueUserSession(rotated.user, rotated.nextRefreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/logout') {
        const body = await readJsonBody(req, 16 * 1024);
        const refreshToken = typeof body.refreshToken === 'string' ? body.refreshToken.trim() : '';
        await cloudStore.revokeRefreshToken(refreshToken);
        sendJson(res, 200, { ok: true }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/auth/me') {
        const payload = requireUserAuth(req);
        const user = await cloudStore.getUserById(payload.sub);
        if (!user) {
          sendJson(res, 404, { error: 'User not found.' }, origin);
          return;
        }
        sendJson(res, 200, { user: sanitizeUser(user) }, origin);
        return;
      }

      // -----------------------------------------------------------------------
      // Authenticated Cloud Synchronization Endpoints (User-Scoped)
      // -----------------------------------------------------------------------
      if (req.method === 'POST' && url.pathname === '/api/v1/sync/push') {
        const payload = requireUserAuth(req);
        const body = await readJsonBody(req, 8 * 1024 * 1024);
        const syncBatchId = typeof body.syncBatchId === 'string' && body.syncBatchId.trim()
          ? body.syncBatchId.trim().slice(0, 100)
          : crypto.randomUUID();
        const records = Array.isArray(body.records) ? body.records : null;
        if (!records) {
          sendJson(res, 400, { error: 'records array is required.' }, origin);
          return;
        }
        if (records.length > 500) {
          sendJson(res, 400, { error: 'Maximum 500 records per sync batch.' }, origin);
          return;
        }
        const result = await cloudStore.pushSyncBatch({
          userId: payload.sub,
          syncBatchId,
          records,
          timezone: typeof body.timezone === 'string' ? body.timezone.slice(0, 64) : 'UTC',
          triggerSource: typeof body.triggerSource === 'string' ? body.triggerSource.slice(0, 32) : 'manual',
        });
        sendJson(res, 200, { ok: true, ...result }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/sync/status') {
        const payload = requireUserAuth(req);
        const user = await cloudStore.getUserById(payload.sub);
        if (!user) {
          sendJson(res, 404, { error: 'User not found.' }, origin);
          return;
        }
        sendJson(
          res,
          200,
          {
            userId: user.userId,
            lastSyncAtMs: user.stats?.lastSyncAtMs || null,
            stats: user.stats || {},
          },
          origin,
        );
        return;
      }

      // -----------------------------------------------------------------------
      // Administrator Auth & Real MongoDB-Backed Analytics APIs (RBAC Isolated)
      // -----------------------------------------------------------------------
      if (req.method === 'POST' && url.pathname === '/api/v1/admin/login') {
        const body = await readJsonBody(req, 16 * 1024);
        const ok = verifyAdminCredentials({
          email: body.email,
          password: body.password,
          configuredEmail: adminEmail,
          configuredHash: adminPasswordHash,
          configuredPlainPassword: adminPassword,
        });
        if (!ok) {
          sendJson(res, 401, { error: 'Invalid administrator credentials.' }, origin);
          return;
        }
        const ttlSeconds = 8 * 3600;
        const token = signJwt(
          { sub: `admin:${adminEmail.toLowerCase()}`, email: adminEmail.toLowerCase(), role: 'admin' },
          adminJwtSecret,
          ttlSeconds,
        );
        sendJson(
          res,
          200,
          {
            accessToken: token,
            expiresAtMs: Date.now() + ttlSeconds * 1000,
            admin: { email: adminEmail.toLowerCase(), role: 'admin' },
          },
          origin,
        );
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/me') {
        const admin = requireAdminAuth(req);
        sendJson(res, 200, { email: admin.email, role: admin.role }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/overview') {
        requireAdminAuth(req);
        const overview = await cloudStore.getAdminOverview();
        sendJson(res, 200, overview, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/users') {
        requireAdminAuth(req);
        const result = await cloudStore.listAdminUsers({
          q: url.searchParams.get('q') || '',
          status: url.searchParams.get('status') || 'all',
          page: url.searchParams.get('page') || 1,
          limit: url.searchParams.get('limit') || 20,
        });
        sendJson(res, 200, result, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname.startsWith('/api/v1/admin/users/')) {
        requireAdminAuth(req);
        const rawUserId = decodeURIComponent(
          url.pathname.slice('/api/v1/admin/users/'.length),
        ).replace(/\/+$/, '');
        if (!rawUserId || rawUserId.includes('/')) {
          sendJson(res, 404, { error: 'User endpoint not found.' }, origin);
          return;
        }
        const detail = await cloudStore.getAdminUserDetail(rawUserId, {
          fromMs: url.searchParams.get('fromMs'),
          toMs: url.searchParams.get('toMs'),
          workoutsPage: url.searchParams.get('workoutsPage') || 1,
          nutritionPage: url.searchParams.get('nutritionPage') || 1,
          limit: url.searchParams.get('limit') || 15,
        });
        if (!detail) {
          sendJson(res, 404, { error: 'User not found.' }, origin);
          return;
        }
        sendJson(res, 200, detail, origin);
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
        let imageBase64 = typeof body.imageBase64 === 'string' ? body.imageBase64.trim() : '';
        if (imageBase64.startsWith('data:')) {
          const commaIdx = imageBase64.indexOf(',');
          if (commaIdx > 0) imageBase64 = imageBase64.slice(commaIdx + 1).trim();
        }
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
          if (idempotencyCache.size >= MAX_IDEMPOTENCY_ENTRIES) {
            const oldestKey = idempotencyCache.keys().next().value;
            if (oldestKey !== undefined) idempotencyCache.delete(oldestKey);
          }
          idempotencyCache.set(dedupKey, cached);
        }

        const analysis = await cached.promise;
        if (process.env.NODE_ENV !== 'test') {
          console.log(
            `[nutrition] POST /analyze-image req=${requestId.slice(0, 8)} bytes=${decodedBytes.length} items=${analysis?.items?.length ?? 0}`,
          );
        }
        sendJson(res, 200, analysis, origin);
        return;
      }

      sendJson(res, 404, { error: 'Endpoint not found.' }, origin);
    } catch (err) {
      const status = Number(err?.statusCode) || 500;
      const code = err?.code || 'INTERNAL_ERROR';
      sendJson(
        res,
        status,
        {
          error: err?.message || 'Internal server error.',
          code,
        },
        origin,
      );
    }
  });
}

const isEntrypoint =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isEntrypoint) {
  loadLocalEnvFile();
  const port = Number(process.env.PORT || 8787);
  const host = process.env.HOST || '0.0.0.0';
  const cloudStore = await connectCloudStore();
  const server = createNutritionBackendServer({ cloudStore });
  server.on('error', (err) => {
    if (err?.code === 'EADDRNOTAVAIL' && host !== '0.0.0.0') {
      console.warn(
        `Host ${host} is unavailable; falling back to 0.0.0.0:${port} so Wi-Fi/local connections work.`,
      );
      server.listen(port, '0.0.0.0');
      return;
    }
    if (err?.code === 'EADDRINUSE') {
      console.error(
        `Port ${port} is already in use. Stop the existing server process holding port ${port} and retry.`,
      );
      process.exit(1);
    }
    throw err;
  });
  server.listen(port, host, () => {
    const visionReady = Boolean(
      process.env.GEMINI_API_KEY &&
      process.env.GEMINI_API_KEY !== 'your_gemini_api_key_here',
    );
    console.log(
      `IRONLOG Nutrition Backend listening on http://${host}:${port} (visionConfigured=${visionReady})`,
    );
    const nets = os.networkInterfaces();
    for (const [ifaceName, addrs] of Object.entries(nets)) {
      for (const addr of addrs || []) {
        if (addr.family === 'IPv4' && !addr.internal) {
          console.log(`  Phone Wi-Fi URL (${ifaceName}): http://${addr.address}:${port}`);
        }
      }
    }
  });
}
