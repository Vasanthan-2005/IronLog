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

export function hashPassword(password) {
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(String(password), salt, 64).toString('hex');
  return `${salt}:${derived}`;
}

export function verifyPassword(password, storedHash) {
  if (!password || !storedHash || !storedHash.includes(':')) return false;
  const [salt, expectedHex] = storedHash.split(':');
  if (!salt || !expectedHex) return false;
  try {
    const derived = crypto.scryptSync(String(password), salt, 64);
    const expected = Buffer.from(expectedHex, 'hex');
    if (derived.length !== expected.length) return false;
    return crypto.timingSafeEqual(derived, expected);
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

export function buildGoogleOAuthUrl({
  clientId,
  redirectUri,
  state,
  codeChallenge,
}) {
  const params = new URLSearchParams({
    client_id: clientId,
    redirect_uri: redirectUri,
    response_type: 'code',
    scope: 'openid email profile',
    access_type: 'offline',
    prompt: 'consent',
    state,
    ...(codeChallenge
      ? {
          code_challenge: codeChallenge,
          code_challenge_method: 'S256',
        }
      : {}),
  });
  return `https://accounts.google.com/o/oauth2/v2/auth?${params.toString()}`;
}

export async function verifyGoogleIdToken(idToken, expectedClientId, { fetchFn = fetch } = {}) {
  if (!idToken || typeof idToken !== 'string') {
    const err = new Error('Google ID token is required.');
    err.statusCode = 400;
    err.code = 'INVALID_GOOGLE_TOKEN';
    throw err;
  }
  const url = `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`;
  const res = await fetchFn(url, { method: 'GET' });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || !data?.sub) {
    const err = new Error(data?.error_description || 'Google ID token verification failed.');
    err.statusCode = 401;
    err.code = 'INVALID_GOOGLE_TOKEN';
    throw err;
  }
  if (expectedClientId && data.aud !== expectedClientId && data.azp !== expectedClientId) {
    const err = new Error('Google token audience mismatch.');
    err.statusCode = 401;
    err.code = 'GOOGLE_AUDIENCE_MISMATCH';
    throw err;
  }
  const emailVerified = data.email_verified === true || data.email_verified === 'true';
  if (!data.email || !emailVerified) {
    const err = new Error('Google account email must be verified.');
    err.statusCode = 401;
    err.code = 'GOOGLE_EMAIL_UNVERIFIED';
    throw err;
  }
  return {
    googleSub: String(data.sub),
    email: String(data.email).toLowerCase().trim(),
    displayName: String(data.name || data.given_name || data.email.split('@')[0]).trim(),
    photoUrl: typeof data.picture === 'string' ? data.picture : null,
  };
}

export async function exchangeGoogleAuthCode({
  code,
  clientId,
  clientSecret,
  redirectUri,
  codeVerifier,
  fetchFn = fetch,
}) {
  const params = new URLSearchParams({
    code,
    client_id: clientId,
    redirect_uri: redirectUri,
    grant_type: 'authorization_code',
    ...(clientSecret ? { client_secret: clientSecret } : {}),
    ...(codeVerifier ? { code_verifier: codeVerifier } : {}),
  });
  const tokenRes = await fetchFn('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: params.toString(),
  });
  const tokenData = await tokenRes.json().catch(() => ({}));
  if (!tokenRes.ok || !tokenData?.id_token) {
    const err = new Error(
      tokenData?.error_description || tokenData?.error || 'Google authorization code exchange failed.',
    );
    err.statusCode = 401;
    err.code = 'GOOGLE_CODE_EXCHANGE_FAILED';
    throw err;
  }
  const profile = await verifyGoogleIdToken(tokenData.id_token, clientId, { fetchFn });
  return {
    profile,
    googleAccessToken: tokenData.access_token || null,
    googleRefreshToken: tokenData.refresh_token || null,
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
