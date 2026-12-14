/**
 * Lightweight Stale-While-Revalidate (SWR) client cache backed by an in-memory Map
 * plus sessionStorage so dashboard metrics, user lists, and user profiles render in 0ms
 * on navigation while fresh data streams quietly in the background.
 */

const MEMORY_CACHE = new Map<string, { data: unknown; storedAtMs: number }>();
const STORAGE_PREFIX = 'ironlog_swr_v1:';
const DEFAULT_MAX_AGE_MS = 5 * 60 * 1000;

export function makeCacheKey(...parts: Array<string | number | null | undefined>): string {
  return parts.map((p) => (p == null ? '' : String(p))).join('|');
}

export function getSwrCache<T>(key: string, maxAgeMs = DEFAULT_MAX_AGE_MS): T | null {
  const now = Date.now();
  const memHit = MEMORY_CACHE.get(key);
  if (memHit) {
    if (now - memHit.storedAtMs <= maxAgeMs) {
      return memHit.data as T;
    }
    MEMORY_CACHE.delete(key);
  }
  if (typeof window === 'undefined' || !window.sessionStorage) return null;
  try {
    const raw = window.sessionStorage.getItem(`${STORAGE_PREFIX}${key}`);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as { data: T; storedAtMs: number };
    if (!parsed || typeof parsed.storedAtMs !== 'number' || now - parsed.storedAtMs > maxAgeMs) {
      window.sessionStorage.removeItem(`${STORAGE_PREFIX}${key}`);
      return null;
    }
    MEMORY_CACHE.set(key, { data: parsed.data, storedAtMs: parsed.storedAtMs });
    return parsed.data;
  } catch {
    return null;
  }
}

export function setSwrCache<T>(key: string, data: T): void {
  const entry = { data, storedAtMs: Date.now() };
  MEMORY_CACHE.set(key, entry);
  if (MEMORY_CACHE.size > 60) {
    const oldestKey = MEMORY_CACHE.keys().next().value;
    if (oldestKey) MEMORY_CACHE.delete(oldestKey);
  }
  if (typeof window === 'undefined' || !window.sessionStorage) return;
  try {
    window.sessionStorage.setItem(`${STORAGE_PREFIX}${key}`, JSON.stringify(entry));
  } catch {
    // Ignore storage quota errors cleanly.
  }
}

export function invalidateSwrCache(): void {
  MEMORY_CACHE.clear();
  if (typeof window === 'undefined' || !window.sessionStorage) return;
  try {
    const toRemove: string[] = [];
    for (let i = 0; i < window.sessionStorage.length; i++) {
      const k = window.sessionStorage.key(i);
      if (k && k.startsWith(STORAGE_PREFIX)) toRemove.push(k);
    }
    for (const k of toRemove) window.sessionStorage.removeItem(k);
  } catch {
    // ignore
  }
}
