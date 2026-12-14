export interface AnatomyManifestRegion {
  id: string;
  nodeName: string;
  subKey: string;
  materialName: string;
  muscleSlug: string;
  label: string;
  side?: string;
  focusTarget?: [number, number, number];
  focusDir?: [number, number, number];
}

export interface AnatomyManifest {
  version: number;
  regions: AnatomyManifestRegion[];
}

const glbBufferCache = new Map<string, Promise<ArrayBuffer>>();
let manifestCachePromise: Promise<AnatomyManifest | null> | null = null;

export function fetchGlbBufferCached(url: string): Promise<ArrayBuffer> {
  const existing = glbBufferCache.get(url);
  if (existing) return existing;
  const req = fetch(url, { cache: 'force-cache' }).then((res) => {
    if (!res.ok) throw new Error(`HTTP ${res.status} loading ${url}`);
    return res.arrayBuffer();
  });
  req.catch(() => glbBufferCache.delete(url));
  glbBufferCache.set(url, req);
  return req;
}

export function fetchManifestCached(): Promise<AnatomyManifest | null> {
  if (manifestCachePromise) return manifestCachePromise;
  manifestCachePromise = fetch('/anatomy/anatomy_manifest.json', { cache: 'force-cache' })
    .then((res) => (res.ok ? (res.json() as Promise<AnatomyManifest>) : null))
    .catch(() => null);
  return manifestCachePromise;
}

export function preloadAnatomyAssets(gender: 'male' | 'female' = 'male'): void {
  if (typeof window === 'undefined') return;
  void fetchManifestCached();
  void fetchGlbBufferCached(gender === 'female' ? '/anatomy/female.glb' : '/anatomy/male.glb').catch(
    () => {},
  );
}
