import crypto from 'node:crypto';

function base64UrlEncode(input) {
  const buf = Buffer.isBuffer(input) ? input : Buffer.from(String(input), 'utf8');
  return buf.toString('base64').replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function base64UrlDecode(str) {
  let padded = String(str).replace(/-/g, '+').replace(/_/g, '/');
  while (padded.length % 4 !== 0) padded += '=';
  return Buffer.from(padded, 'base64');
}

export function signJwt(payload, secret, ttlSeconds = 3600) {
  if (!secret || secret.length < 16) {
    const err = new Error('JWT signing secret is not configured on the server.');
    err.statusCode = 500;
    err.code = 'AUTH_CONFIG_ERROR';
    throw err;
  }
  const nowSec = Math.floor(Date.now() / 1000);
  const fullPayload = {
    ...payload,
    iss: 'ironlog-backend',
    iat: nowSec,
    exp: nowSec + ttlSeconds,
  };
  const headerB64 = base64UrlEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const payloadB64 = base64UrlEncode(JSON.stringify(fullPayload));
  const data = `${headerB64}.${payloadB64}`;
  const sig = crypto.createHmac('sha256', secret).update(data).digest();
  return `${data}.${base64UrlEncode(sig)}`;
}

export function verifyJwt(token, secret) {
  if (!token || typeof token !== 'string' || !secret) return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [headerB64, payloadB64, sigB64] = parts;
  try {
    const header = JSON.parse(base64UrlDecode(headerB64).toString('utf8'));
    if (header?.alg !== 'HS256') return null;

    const expectedSig = crypto
      .createHmac('sha256', secret)
      .update(`${headerB64}.${payloadB64}`)
      .digest();
    const providedSig = base64UrlDecode(sigB64);
    if (
      providedSig.length !== expectedSig.length ||
      !crypto.timingSafeEqual(expectedSig, providedSig)
    ) {
      return null;
    }

    const payload = JSON.parse(base64UrlDecode(payloadB64).toString('utf8'));
    if (!payload || typeof payload !== 'object') return null;
    if (payload.iss !== 'ironlog-backend') return null;
    if (typeof payload.exp !== 'number' || payload.exp <= Math.floor(Date.now() / 1000)) {
      return null;
    }
    return payload;
  } catch {
    return null;
  }
}

const SCRYPT2_OPTS = { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };
const SCRYPT3_OPTS = { N: 16384, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };

/**
 * Hashes a password using portable salted scrypt (N=16384, r=8, p=1) with an
 * explicit 64 MiB maxmem ceiling so low-memory containers (e.g. Render 512MB /
 * Node 22 LTS) never fail OpenSSL's 32 MiB default limit and hashes remain
 * cross-version verifiable between Node 22 and Node 24+.
 */
export function hashPassword(password) {
  const pwd = String(password || '');
  const saltHex = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(pwd, saltHex, 64, SCRYPT3_OPTS).toString('hex');
  return `scrypt3$${saltHex}$${derived}`;
}

export function verifyPassword(password, storedHash) {
  if (!password || !storedHash) return false;
  const pwd = String(password);
  try {
    if (storedHash.startsWith('argon2id$')) {
      if (typeof crypto.argon2Sync !== 'function') return false;
      const parts = storedHash.split('$');
      if (parts.length !== 3) return false;
      const salt = Buffer.from(parts[1], 'hex');
      const expected = Buffer.from(parts[2], 'hex');
      const derived = crypto.argon2Sync('argon2id', {
        message: Buffer.from(pwd, 'utf8'),
        nonce: salt,
        parallelism: 1,
        tagLength: expected.length,
        memory: 19456,
        passes: 2,
      });
      return derived.length === expected.length && crypto.timingSafeEqual(derived, expected);
    }

    if (storedHash.startsWith('scrypt3$')) {
      const parts = storedHash.split('$');
      if (parts.length !== 3) return false;
      const [, saltHex, expectedHex] = parts;
      const derived = crypto.scryptSync(pwd, saltHex, 64, SCRYPT3_OPTS);
      const expected = Buffer.from(expectedHex, 'hex');
      return derived.length === expected.length && crypto.timingSafeEqual(derived, expected);
    }

    if (storedHash.startsWith('scrypt2$')) {
      const parts = storedHash.split('$');
      if (parts.length !== 3) return false;
      const [, saltHex, expectedHex] = parts;
      const derived = crypto.scryptSync(pwd, saltHex, 64, SCRYPT2_OPTS);
      const expected = Buffer.from(expectedHex, 'hex');
      return derived.length === expected.length && crypto.timingSafeEqual(derived, expected);
    }

    if (storedHash.includes(':')) {
      const [salt, expectedHex] = storedHash.split(':');
      if (!salt || !expectedHex) return false;
      const derived = crypto.scryptSync(pwd, salt, 64, SCRYPT3_OPTS);
      const expected = Buffer.from(expectedHex, 'hex');
      return derived.length === expected.length && crypto.timingSafeEqual(derived, expected);
    }
    return false;
  } catch {
    return false;
  }
}

export function sha256Hex(value) {
  return crypto.createHash('sha256').update(String(value)).digest('hex');
}

export function extractBearerToken(req) {
  const auth = req.headers?.authorization;
  if (!auth || typeof auth !== 'string') return null;
  const trimmed = auth.trim();
  if (!trimmed.toLowerCase().startsWith('bearer ')) return null;
  return trimmed.slice(7).trim() || null;
}

export function normalizeEmail(email) {
  return String(email || '').trim().toLowerCase();
}

export function isValidEmail(email) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizeEmail(email));
}

export function getClientIp(req) {
  // Set by the proxy in front of the host; unlike x-forwarded-for it cannot be made up by the caller.
  const real = req.headers?.['cf-connecting-ip'];
  if (typeof real === 'string' && real.trim()) return real.trim();
  const fwd = req.headers?.['x-forwarded-for'];
  if (typeof fwd === 'string' && fwd.trim()) {
    return fwd.split(',')[0].trim();
  }
  return req.socket?.remoteAddress || 'unknown';
}

/**
 * In-memory sliding-window rate limiter to protect auth & admin password reset routes.
 */
export function createRateLimiter({ maxAttempts = 5, windowMs = 15 * 60 * 1000 } = {}) {
  const buckets = new Map();
  return {
    check(key) {
      const now = Date.now();
      const cutoff = now - windowMs;
      const prev = (buckets.get(key) || []).filter((ts) => ts > cutoff);
      if (prev.length >= maxAttempts) {
        const retryAfterSec = Math.max(1, Math.ceil((prev[0] + windowMs - now) / 1000));
        buckets.set(key, prev);
        return { allowed: false, remaining: 0, retryAfterSec };
      }
      prev.push(now);
      buckets.set(key, prev);
      if (buckets.size > 5000) {
        for (const [k, list] of buckets.entries()) {
          if (list.every((ts) => ts <= cutoff)) buckets.delete(k);
        }
      }
      return { allowed: true, remaining: maxAttempts - prev.length, retryAfterSec: 0 };
    },
    reset(key) {
      buckets.delete(key);
    },
  };
}

export function verifyAdminCredentials({
  email,
  password,
  configuredEmail,
  configuredHash,
  configuredPlainPassword,
}) {
  if (!configuredEmail || (!configuredHash && !configuredPlainPassword)) {
    const err = new Error('Administrator credentials are not configured on the server.');
    err.statusCode = 503;
    err.code = 'ADMIN_NOT_CONFIGURED';
    throw err;
  }
  const normInputEmail = String(email || '').trim().toLowerCase();
  const normConfigEmail = String(configuredEmail).trim().toLowerCase();
  if (!normInputEmail || normInputEmail !== normConfigEmail) {
    return false;
  }
  if (configuredHash) {
    return verifyPassword(password, configuredHash);
  }
  const a = Buffer.from(String(password || ''), 'utf8');
  const b = Buffer.from(String(configuredPlainPassword), 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}
