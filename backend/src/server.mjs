import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import zlib from 'node:zlib';
import { analyzeFoodPhotoWithGemini } from './vision_analyzer.mjs';
import { searchOnlineNutritionFoods } from './nutrition_reference.mjs';
import { MAX_PHOTO_BYTES, createInMemoryCloudStore, createResilientCloudStore } from './cloud_store.mjs';
import { createMyverseIdVerifier } from './myverse_id.mjs';
import {
  createRateLimiter,
  extractBearerToken,
  getClientIp,
  hashPassword,
  isValidEmail,
  normalizeEmail,
  signJwt,
  verifyAdminCredentials,
  verifyJwt,
  verifyPassword,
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
  const payloadStr = JSON.stringify(body);
  if (res.ironlogAcceptGzip && payloadStr.length >= 2048) {
    const gzipped = zlib.gzipSync(payloadStr, { level: 6 });
    headers['Content-Encoding'] = 'gzip';
    headers.Vary = headers.Vary ? `${headers.Vary}, Accept-Encoding` : 'Accept-Encoding';
    res.writeHead(statusCode, headers);
    res.end(gzipped);
    return;
  }
  res.writeHead(statusCode, headers);
  res.end(payloadStr);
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
 * Creates the unified IRONLOG HTTP backend (Nutrition AI, User Auth, Offline Sync, & Admin APIs).
 * Database credentials, auth secrets, and AI keys stay strictly server-side.
 */
export function createNutritionBackendServer({
  analyzeFn = analyzeFoodPhotoWithGemini,
  searchFn = searchOnlineNutritionFoods,
  cloudStore = createInMemoryCloudStore(),
  clientAppToken = process.env.CLIENT_APP_TOKEN || '',
  allowedOrigins = process.env.ALLOWED_ORIGINS || '*',
  maxImageBytes = DEFAULT_MAX_IMAGE_BYTES,
  maxAnalysesPerHour = 60,
  jwtSecret = process.env.JWT_SECRET || '',
  adminJwtSecret = process.env.ADMIN_JWT_SECRET || '',
  myverseIdPublicKey = process.env.MYVERSE_ID_PUBLIC_KEY || '',
  adminEmail = process.env.ADMIN_EMAIL || '',
  adminPasswordHash = process.env.ADMIN_PASSWORD_HASH || '',
  adminPassword = process.env.ADMIN_PASSWORD || '',
} = {}) {
  /** @type {Map<string, { expiresAt: number, promise: Promise<object> }>} */
  const idempotencyCache = new Map();
  const resetRateLimiter = createRateLimiter({ maxAttempts: 5, windowMs: 15 * 60 * 1000 });
  const authRateLimiter = createRateLimiter({ maxAttempts: 25, windowMs: 15 * 60 * 1000 });
  const adminRateLimiter = createRateLimiter({ maxAttempts: 10, windowMs: 15 * 60 * 1000 });
  const registerRateLimiter = createRateLimiter({ maxAttempts: 40, windowMs: 15 * 60 * 1000 });
  // Every analysis costs quota of the vision service, and people without an account may use it too.
  const analysisRateLimiter = createRateLimiter({ maxAttempts: maxAnalysesPerHour, windowMs: 60 * 60 * 1000 });

  /** Answers 429 and returns true when `key` has used up its attempts. */
  function isLimited(limiter, key, message, res, origin) {
    const { allowed, retryAfterSec } = limiter.check(key);
    if (allowed) return false;
    const wait = retryAfterSec < 90 ? `${retryAfterSec} seconds` : `${Math.ceil(retryAfterSec / 60)} minutes`;
    sendJson(res, 429, { error: `${message} Try again in ${wait}.`, code: 'RATE_LIMITED', retryAfterSec }, origin);
    return true;
  }

  function pruneExpiredCache() {
    const now = Date.now();
    for (const [key, entry] of idempotencyCache.entries()) {
      if (entry.expiresAt <= now) {
        idempotencyCache.delete(key);
      }
    }
  }

  const verifyMyverseId = createMyverseIdVerifier(myverseIdPublicKey, 'ironlog');

  function requireUserAuth(req) {
    const token = extractBearerToken(req);
    let payload = verifyJwt(token, jwtSecret);
    if (!payload && verifyMyverseId) {
      // MYVERSE ID single sign-on: maps to the IronLog account it was linked to.
      const id = verifyMyverseId(token);
      if (id) payload = { sub: id.linkedUserId, email: id.email, role: 'user', viaMyverseId: true };
    }
    if (!payload || payload.role !== 'user' || !payload.sub) {
      const err = new Error('Authentication required or session expired.');
      err.statusCode = 401;
      err.code = 'UNAUTHORIZED';
      throw err;
    }
    return payload;
  }

  async function requireActiveUserSession(req) {
    const payload = requireUserAuth(req);
    const user = await cloudStore.getUserById(payload.sub);
    if (!user) {
      const err = new Error('User not found.');
      err.statusCode = 404;
      err.code = 'USER_NOT_FOUND';
      throw err;
    }
    if (user.accountStatus === 'disabled') {
      const err = new Error('This account has been disabled.');
      err.statusCode = 403;
      err.code = 'ACCOUNT_DISABLED';
      throw err;
    }
    if (
      !payload.viaMyverseId &&
      (Number(payload.sv) || 1) < (Number(user.sessionVersion) || 1)
    ) {
      const err = new Error('Session invalidated after password reset. Please sign in again.');
      err.statusCode = 401;
      err.code = 'SESSION_INVALIDATED';
      throw err;
    }
    return { payload, user };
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

  function issueUserSession(user, refreshToken, ttlSeconds = 7 * 86400) {
    const accessToken = signJwt(
      {
        sub: user.userId,
        email: user.email,
        role: 'user',
        sv: Number(user.sessionVersion) || 1,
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

  function issueAdminSession(adminEmailStr, refreshToken, ttlSeconds = 7 * 86400) {
    const cleanEmail = String(adminEmailStr || '').trim().toLowerCase();
    const accessToken = signJwt(
      { sub: `admin:${cleanEmail}`, email: cleanEmail, role: 'admin' },
      adminJwtSecret,
      ttlSeconds,
    );
    return {
      accessToken,
      refreshToken,
      expiresAtMs: Date.now() + ttlSeconds * 1000,
      admin: { email: cleanEmail, role: 'admin' },
    };
  }

  const httpServer = http.createServer(async (req, res) => {
    const origin = resolveCorsOrigin(allowedOrigins, req.headers.origin);
    res.ironlogAcceptGzip = String(req.headers['accept-encoding'] || '').includes('gzip');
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
              '/api/v1/auth/register',
              '/api/v1/auth/login',
              '/api/v1/auth/refresh',
              '/api/v1/auth/logout',
              '/api/v1/auth/forgot-password-verify-admin',
              '/api/v1/auth/forgot-password-admin-reset',
              '/api/v1/auth/me',
              '/api/v1/sync/push',
              '/api/v1/sync/pull',
              '/api/v1/sync/status',
              '/api/v1/sync/inventory',
              '/api/v1/sync/photos/:id',
              '/api/v1/admin/login',
              '/api/v1/admin/refresh',
              '/api/v1/admin/logout',
              '/api/v1/admin/overview',
              '/api/v1/admin/users',
            ],
          },
          origin,
        );
        return;
      }

      if (req.method === 'GET' && url.pathname === '/health') {
        if (url.searchParams.get('warm') === '1' && typeof cloudStore.prewarmIfReady === 'function') {
          cloudStore.prewarmIfReady();
        }
        const visionConfigured = Boolean(
          process.env.GEMINI_API_KEY &&
          process.env.GEMINI_API_KEY !== 'your_gemini_api_key_here',
        );
        const usdaConfigured = Boolean(
          process.env.USDA_API_KEY &&
          process.env.USDA_API_KEY !== 'your_usda_api_key_here',
        );
        const userAuthConfigured = Boolean(jwtSecret && jwtSecret.length >= 16);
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
            ...(cloudStore.lastError ? { mongoError: cloudStore.lastError } : {}),
            userAuthConfigured,
            adminAuthConfigured,
          },
          origin,
        );
        return;
      }

      // -----------------------------------------------------------------------
      // Email/Password Registration & Persistent User Session Endpoints
      // -----------------------------------------------------------------------
      if (req.method === 'POST' && url.pathname === '/api/v1/auth/register') {
        const body = await readJsonBody(req, 32 * 1024);
        const email = normalizeEmail(body.email);
        const password = typeof body.password === 'string' ? body.password : '';
        const displayName = typeof body.displayName === 'string' ? body.displayName.trim() : '';

        if (!isValidEmail(email)) {
          sendJson(res, 400, { error: 'Enter a valid email address.' }, origin);
          return;
        }
        if (password.length < 6) {
          sendJson(
            res,
            400,
            { error: 'Password must be at least 6 characters long.' },
            origin,
          );
          return;
        }

        if (isLimited(registerRateLimiter, getClientIp(req), 'Too many new accounts from this connection.', res, origin)) return;
        const passwordHash = hashPassword(password);
        const user = await cloudStore.registerUser({ email, passwordHash, displayName });
        const refreshToken = await cloudStore.issueRefreshToken(user.userId);
        sendJson(res, 201, issueUserSession(user, refreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/login') {
        const ip = getClientIp(req);
        const body = await readJsonBody(req, 32 * 1024);
        const email = normalizeEmail(body.email);
        const password = typeof body.password === 'string' ? body.password : '';

        const limitCheck = authRateLimiter.check(`login:${ip}:${email}`);
        if (!limitCheck.allowed) {
          sendJson(
            res,
            429,
            {
              error: `Too many login attempts. Retry in ${limitCheck.retryAfterSec}s.`,
              code: 'RATE_LIMITED',
              retryAfterSec: limitCheck.retryAfterSec,
            },
            origin,
          );
          return;
        }

        if (!email || !password) {
          sendJson(res, 400, { error: 'Email and password are required.' }, origin);
          return;
        }

        const existing = await cloudStore.findUserByEmail(email);
        if (!existing || !existing.passwordHash || !verifyPassword(password, existing.passwordHash)) {
          sendJson(res, 401, { error: 'Invalid email or password.' }, origin);
          return;
        }
        if (existing.accountStatus === 'disabled') {
          sendJson(res, 403, { error: 'This account has been disabled.' }, origin);
          return;
        }

        authRateLimiter.reset(`login:${ip}:${email}`);
        const user = (await cloudStore.touchUserLogin(existing.userId)) || existing;
        const refreshToken = await cloudStore.issueRefreshToken(user.userId);
        sendJson(res, 200, issueUserSession(user, refreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/forgot-password-verify-admin') {
        const ip = getClientIp(req);
        const body = await readJsonBody(req, 16 * 1024);
        const adminEmailInput = normalizeEmail(body.adminEmail ?? body.adminIdentifier);
        const adminPasswordInput = typeof body.adminPassword === 'string' ? body.adminPassword : '';

        const rateKey = `verify_admin:${ip}:${adminEmailInput || 'anon'}`;
        const rateCheck = resetRateLimiter.check(rateKey);
        if (!rateCheck.allowed) {
          await cloudStore.recordPasswordResetLog({
            adminEmail: adminEmailInput,
            ip,
            outcome: 'verify_rate_limited',
          }).catch(() => {});
          sendJson(
            res,
            429,
            {
              error: `Too many administrator verification attempts. Please wait ${rateCheck.retryAfterSec}s and try again.`,
              code: 'RATE_LIMITED',
              retryAfterSec: rateCheck.retryAfterSec,
            },
            origin,
          );
          return;
        }

        if (!adminEmailInput || !adminPasswordInput) {
          sendJson(
            res,
            400,
            { error: 'Administrator email/ID and password are required.' },
            origin,
          );
          return;
        }

        let adminValid = false;
        try {
          adminValid = verifyAdminCredentials({
            email: adminEmailInput,
            password: adminPasswordInput,
            configuredEmail: adminEmail,
            configuredHash: adminPasswordHash,
            configuredPlainPassword: adminPassword,
          });
        } catch (err) {
          if (err?.code === 'ADMIN_NOT_CONFIGURED') throw err;
          adminValid = false;
        }

        if (!adminValid) {
          await cloudStore.recordPasswordResetLog({
            adminEmail: adminEmailInput,
            ip,
            outcome: 'verify_denied',
          }).catch(() => {});
          sendJson(
            res,
            401,
            {
              error: 'Administrator verification failed. Check administrator credentials and try again.',
              code: 'ADMIN_VERIFICATION_FAILED',
            },
            origin,
          );
          return;
        }

        resetRateLimiter.reset(rateKey);
        const { verificationToken, expiresAtMs } = await cloudStore.issueAdminResetToken({
          adminEmail: adminEmailInput,
          ip,
          ttlSeconds: 600,
        });
        await cloudStore.recordPasswordResetLog({
          adminEmail: adminEmailInput,
          ip,
          outcome: 'verify_granted',
        }).catch(() => {});

        sendJson(
          res,
          200,
          {
            ok: true,
            verificationToken,
            expiresAtMs,
            message: 'Administrator verified. Enter and confirm the new password.',
          },
          origin,
        );
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/auth/forgot-password-admin-reset') {
        const ip = getClientIp(req);
        const body = await readJsonBody(req, 32 * 1024);
        const verificationToken = typeof body.verificationToken === 'string'
          ? body.verificationToken.trim()
          : '';
        const userIdentifier = String(body.userIdentifier ?? body.email ?? '').trim();
        const newPassword = typeof body.newPassword === 'string' ? body.newPassword : '';
        const confirmPassword = typeof body.confirmPassword === 'string' ? body.confirmPassword : '';

        const rateKey = `reset:${ip}:${userIdentifier.toLowerCase() || 'unknown'}`;
        const rateCheck = resetRateLimiter.check(rateKey);
        if (!rateCheck.allowed) {
          await cloudStore.recordPasswordResetLog({
            targetIdentifier: userIdentifier,
            ip,
            outcome: 'rate_limited',
          }).catch(() => {});
          sendJson(
            res,
            429,
            {
              error: `Too many reset attempts. Please wait ${rateCheck.retryAfterSec}s and try again.`,
              code: 'RATE_LIMITED',
              retryAfterSec: rateCheck.retryAfterSec,
            },
            origin,
          );
          return;
        }

        if (!verificationToken) {
          await cloudStore.recordPasswordResetLog({
            targetIdentifier: userIdentifier,
            ip,
            outcome: 'missing_verification_token',
          }).catch(() => {});
          sendJson(
            res,
            401,
            {
              error: 'Administrator verification is required before resetting a password.',
              code: 'ADMIN_VERIFICATION_REQUIRED',
            },
            origin,
          );
          return;
        }

        if (!userIdentifier || !newPassword || !confirmPassword) {
          sendJson(
            res,
            400,
            { error: 'User email/ID, new password, and confirmation are required.' },
            origin,
          );
          return;
        }
        if (confirmPassword !== newPassword) {
          sendJson(res, 400, { error: 'New password and confirmation do not match.' }, origin);
          return;
        }
        if (newPassword.length < 8 || !/[a-zA-Z]/.test(newPassword) || !/\d/.test(newPassword)) {
          sendJson(
            res,
            400,
            { error: 'New password must be at least 8 characters and include letters and numbers.' },
            origin,
          );
          return;
        }

        // Single-use backend verification token prevents bypassing Step 1 via direct requests.
        const tokenRecord = await cloudStore.consumeAdminResetToken(verificationToken);
        if (!tokenRecord) {
          await cloudStore.recordPasswordResetLog({
            targetIdentifier: userIdentifier,
            ip,
            outcome: 'invalid_or_expired_token',
          }).catch(() => {});
          sendJson(
            res,
            401,
            {
              error: 'Administrator verification expired or invalid. Verify administrator credentials again.',
              code: 'ADMIN_VERIFICATION_EXPIRED',
            },
            origin,
          );
          return;
        }

        const targetUser = await cloudStore.findUserByEmailOrId(userIdentifier);
        if (!targetUser) {
          await cloudStore.recordPasswordResetLog({
            targetIdentifier: userIdentifier,
            adminEmail: tokenRecord.adminEmail,
            ip,
            outcome: 'denied',
          }).catch(() => {});
          sendJson(
            res,
            404,
            {
              error: 'Password reset could not be completed. Verify the target user details and try again.',
              code: 'RESET_TARGET_NOT_FOUND',
            },
            origin,
          );
          return;
        }

        const newHash = hashPassword(newPassword);
        await cloudStore.resetUserPassword({
          userId: targetUser.userId,
          newPasswordHash: newHash,
        });
        await cloudStore.recordPasswordResetLog({
          targetUserId: targetUser.userId,
          targetEmail: targetUser.email,
          adminEmail: tokenRecord.adminEmail,
          ip,
          outcome: 'success',
        }).catch(() => {});
        resetRateLimiter.reset(rateKey);

        sendJson(
          res,
          200,
          {
            ok: true,
            message: 'Password reset completed. All previous sessions have been signed out.',
          },
          origin,
        );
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
            { error: 'Session expired. Please sign in again.', code: 'REFRESH_EXPIRED' },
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
        const { user } = await requireActiveUserSession(req);
        sendJson(res, 200, { user: sanitizeUser(user) }, origin);
        return;
      }

      // -----------------------------------------------------------------------
      // Authenticated Cloud Synchronization Endpoints (User-Scoped)
      // -----------------------------------------------------------------------
      if (req.method === 'POST' && url.pathname === '/api/v1/sync/push') {
        const { payload } = await requireActiveUserSession(req);
        // Never acknowledge data that would only live in memory: the phone would
        // delete its outbox and the records would vanish on the next restart.
        if (process.env.NODE_ENV === 'production' && cloudStore.isMongo === false) {
          sendJson(res, 503, { error: 'Cloud database unavailable. Your data stays queued on the device.', code: 'STORE_UNAVAILABLE' }, origin);
          return;
        }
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

      if (req.method === 'GET' && url.pathname === '/api/v1/sync/pull') {
        const { payload } = await requireActiveUserSession(req);
        const sinceMs = Number(url.searchParams.get('sinceMs')) || 0;
        const snapshot = await cloudStore.pullUserSnapshot(payload.sub, { sinceMs });
        if (!snapshot) {
          sendJson(res, 404, { error: 'User not found.' }, origin);
          return;
        }
        sendJson(res, 200, { ok: true, ...snapshot }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/sync/inventory') {
        const { payload } = await requireActiveUserSession(req);
        const inventory = await cloudStore.getUserInventory(payload.sub);
        if (!inventory) {
          sendJson(res, 404, { error: 'User not found.' }, origin);
          return;
        }
        sendJson(res, 200, { ok: true, ...inventory }, origin);
        return;
      }

      // Progress photos: the image itself, stored per user next to its record.
      if (url.pathname.startsWith('/api/v1/sync/photos/') && (req.method === 'PUT' || req.method === 'GET')) {
        const { payload } = await requireActiveUserSession(req);
        const photoId = decodeURIComponent(url.pathname.slice('/api/v1/sync/photos/'.length));
        if (!/^[A-Za-z0-9_-]{1,100}$/.test(photoId)) {
          sendJson(res, 400, { error: 'Invalid photo id.' }, origin);
          return;
        }
        if (req.method === 'GET') {
          const photo = await cloudStore.getPhotoFile(payload.sub, photoId);
          if (!photo) {
            sendJson(res, 404, { error: 'Photo not found.' }, origin);
            return;
          }
          res.writeHead(200, { 'Content-Type': photo.contentType, 'Content-Length': photo.data.length, 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff' });
          res.end(photo.data);
          return;
        }
        if (process.env.NODE_ENV === 'production' && cloudStore.isMongo === false) {
          sendJson(res, 503, { error: 'Cloud database unavailable.', code: 'STORE_UNAVAILABLE' }, origin);
          return;
        }
        const contentType = String(req.headers['content-type'] || '').split(';')[0].trim();
        if (!['image/jpeg', 'image/png', 'image/webp', 'image/heic'].includes(contentType)) {
          sendJson(res, 415, { error: 'Unsupported image type.' }, origin);
          return;
        }
        const chunks = [];
        let size = 0;
        for await (const chunk of req) {
          size += chunk.length;
          if (size > MAX_PHOTO_BYTES) {
            sendJson(res, 413, { error: 'Photo is too large (12 MB maximum).' }, origin);
            return;
          }
          chunks.push(chunk);
        }
        if (size === 0) {
          sendJson(res, 400, { error: 'Empty photo.' }, origin);
          return;
        }
        sendJson(res, 200, { ok: true, ...(await cloudStore.savePhotoFile(payload.sub, photoId, Buffer.concat(chunks), contentType)) }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/sync/status') {
        const { user } = await requireActiveUserSession(req);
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
        const ip = getClientIp(req);
        if (isLimited(adminRateLimiter, ip, 'Too many login attempts.', res, origin)) return;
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
        adminRateLimiter.reset(ip);
        const refreshToken = await cloudStore.issueAdminRefreshToken(adminEmail);
        sendJson(res, 200, issueAdminSession(adminEmail, refreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/admin/refresh') {
        const body = await readJsonBody(req, 16 * 1024);
        const refreshToken = typeof body.refreshToken === 'string' ? body.refreshToken.trim() : '';
        const rotated = await cloudStore.rotateAdminRefreshToken(refreshToken);
        if (!rotated) {
          sendJson(
            res,
            401,
            { error: 'Admin session expired. Please sign in again.', code: 'ADMIN_REFRESH_EXPIRED' },
            origin,
          );
          return;
        }
        sendJson(res, 200, issueAdminSession(rotated.adminEmail, rotated.nextRefreshToken), origin);
        return;
      }

      if (req.method === 'POST' && url.pathname === '/api/v1/admin/logout') {
        const body = await readJsonBody(req, 16 * 1024);
        const refreshToken = typeof body.refreshToken === 'string' ? body.refreshToken.trim() : '';
        await cloudStore.revokeAdminRefreshToken(refreshToken);
        sendJson(res, 200, { ok: true }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/me') {
        const admin = requireAdminAuth(req);
        sendJson(res, 200, { email: admin.email, role: admin.role }, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/overview') {
        requireAdminAuth(req);
        const overview = await cloudStore.getAdminOverview({
          fromMs: url.searchParams.get('fromMs'),
          toMs: url.searchParams.get('toMs'),
        });
        sendJson(res, 200, overview, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/preferences') {
        const admin = requireAdminAuth(req);
        const prefs = await cloudStore.getAdminPreferences(admin.email || admin.sub || 'admin');
        sendJson(res, 200, prefs, origin);
        return;
      }

      if (req.method === 'PUT' && url.pathname === '/api/v1/admin/preferences') {
        const admin = requireAdminAuth(req);
        const body = await readJsonBody(req);
        const saved = await cloudStore.saveAdminPreferences(admin.email || admin.sub || 'admin', body);
        sendJson(res, 200, saved, origin);
        return;
      }

      if (req.method === 'GET' && url.pathname === '/api/v1/admin/users') {
        requireAdminAuth(req);
        const result = await cloudStore.listAdminUsers({
          q: url.searchParams.get('q') || '',
          status: url.searchParams.get('status') || 'all',
          sortBy: url.searchParams.get('sortBy') || 'registered',
          sortDir: url.searchParams.get('sortDir') || 'desc',
          fromMs: url.searchParams.get('fromMs'),
          toMs: url.searchParams.get('toMs'),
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
          weekStartDay: url.searchParams.get('weekStartDay') || 1,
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
          if (isLimited(analysisRateLimiter, getClientIp(req), 'That was a lot of photos in one hour.', res, origin)) return;
          const promise = analyzeFn({
            imageBase64,
            mimeType: mimeType === 'image/jpg' ? 'image/jpeg' : mimeType,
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
      const isBadAddress = err instanceof URIError || err?.code === 'ERR_INVALID_URL';
      const status = Number(err?.statusCode) || (isBadAddress ? 400 : 500);
      if (err?.statusCode) {
        sendJson(res, status, { error: err.message || 'Internal server error.', code: err.code || 'INTERNAL_ERROR' }, origin);
        return;
      }
      // Not expected: the details belong in the log, not in the answer.
      if (status === 500 && process.env.NODE_ENV !== 'test') {
        console.error(`[server] ${req.method} ${String(req.url).split('?')[0]}:`, err);
      }
      if (res.headersSent) {
        res.destroy();
        return;
      }
      sendJson(
        res,
        status,
        status === 400
          ? { error: 'Invalid address.', code: 'BAD_REQUEST' }
          : { error: 'The server could not finish this. Please try again.', code: 'INTERNAL_ERROR' },
        origin,
      );
    }
  });
  // Align HTTP keep-alive slightly above reverse proxy idle timeouts (Render/Cloudflare).
  httpServer.keepAliveTimeout = 61000;
  httpServer.headersTimeout = 65000;
  httpServer.requestTimeout = 90000;
  return httpServer;
}

const isEntrypoint =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isEntrypoint) {
  loadLocalEnvFile();
  const port = Number(process.env.PORT || 8787);
  const host = process.env.HOST || '0.0.0.0';
  // Start background Mongo connection without blocking port bind so Render/health checks pass immediately.
  const cloudStore = await createResilientCloudStore({ deferInitialConnect: true });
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
  // The host stops the old server when a new version starts: finish what is being answered.
  process.once('SIGTERM', () => {
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 20_000).unref();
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
