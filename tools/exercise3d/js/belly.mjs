// adds the belly map to a body: how close every spot of a muscle is to its middle (1) or to its edge and tendons (0).
// The app lets the colour of a trained muscle glow by this map, so that it is round and separated from its neighbours.
//   node belly.mjs <in.glb> <out.glb> [size]
import fs from 'fs'; import path from 'path'; import { createRequire } from 'module'; import { pathToFileURL } from 'url';
const base = path.resolve(import.meta.dirname, '..'), req = createRequire(pathToFileURL(base + '/x.js')), im = n => import(pathToFileURL(req.resolve(n)).href);
const { NodeIO } = await im('@gltf-transform/core'); const { ALL_EXTENSIONS, EXTMeshoptCompression } = await im('@gltf-transform/extensions');
const { MeshoptEncoder, MeshoptDecoder } = await im('meshoptimizer'); const sharp = (await im('sharp')).default;
await MeshoptEncoder.ready; await MeshoptDecoder.ready;
const [, , inp, out, size = '1024'] = process.argv, S = +size, t0 = Date.now();
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.encoder': MeshoptEncoder, 'meshopt.decoder': MeshoptDecoder });
const doc = await io.read(inp), root = doc.getRoot();
root.listTextures().filter(t => t.getName() === 'belly').forEach(t => t.dispose());

// ---- all faces of the skin and the clothes, corners at the same place joined
const region = n => /^(?:muscle|cloth)_mat_(.+)$/.exec(n)?.[1];
const ids = new Map(), P = [], F = [], R = [], UV = [], names = ['base'];
let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
const parts = [];
for (const node of root.listNodes()) { const mesh = node.getMesh(); if (!mesh) continue; const M = node.getWorldMatrix();
  for (const pr of mesh.listPrimitives()) { const mat = pr.getMaterial().getName(); if (mat.startsWith('prop_')) continue; parts.push({ pr, M, name: region(mat) || 'base', fabric: mat.startsWith('cloth') }); } }
const v = [0, 0, 0], world = (a, i, M) => { a.getElement(i, v); return [0, 1, 2].map(k => M[k] * v[0] + M[4 + k] * v[1] + M[8 + k] * v[2] + M[12 + k]); };
for (const { pr, M } of parts) { const a = pr.getAttribute('POSITION'); for (let i = 0; i < a.getCount(); i++) { const p = world(a, i, M); for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], p[k]); hi[k] = Math.max(hi[k], p[k]); } } }
const H = hi[1] - lo[1], q = H * 2e-5;
for (const { pr, M, name } of parts) {
  if (!names.includes(name)) names.push(name); const r = names.indexOf(name), a = pr.getAttribute('POSITION'), t = pr.getAttribute('TEXCOORD_0'), ix = pr.getIndices(), n = ix.getCount(), local = new Map(), uv = [0, 0];
  const at = i => { let j = local.get(i); if (j === undefined) { const p = world(a, i, M), k = p.map(x => Math.round(x / q)).join(); j = ids.get(k); if (j === undefined) { j = P.length; P.push(p); ids.set(k, j); } local.set(i, j); } return j; };
  for (let i = 0; i < n; i += 3) { const c = [0, 1, 2].map(k => ix.getScalar(i + k)); F.push(c.map(at)); R.push(r); UV.push(c.map(k => { t.getElement(k, uv); return [uv[0], uv[1]]; })); }
}

// ---- edges of the muscles: where two regions meet
const edges = new Map(); F.forEach((f, i) => { for (let k = 0; k < 3; k++) { const a = f[k], b = f[(k + 1) % 3], key = a < b ? a * 4194304 + b : b * 4194304 + a; const e = edges.get(key); if (e) e.push(i); else edges.set(key, [i]); } });
const rim = names.map(() => new Set()); let open = 0;
for (const [key, fs_] of edges) { const a = Math.floor(key / 4194304), b = key % 4194304, rs = new Set(fs_.map(i => R[i])); if (rs.size > 1) for (const r of rs) { rim[r].add(a); rim[r].add(b); } else if (fs_.length === 1) { open++; rim[R[fs_[0]]].add(-a - 1); rim[R[fs_[0]]].add(-b - 1); } }
// an open edge counts as an edge of the muscle only where the same muscle does not go on right behind it (skin and shorts are two layers)
const cell = H * .012, grid = names.map(() => new Map()), ck = p => p.map(x => Math.floor(x / cell)).join(); const seenV = names.map(() => new Set());
F.forEach((f, i) => f.forEach(j => { const r = R[i]; if (seenV[r].has(j)) return; seenV[r].add(j); const k = ck(P[j]); (grid[r].get(k) || grid[r].set(k, []).get(k)).push(j); }));
const adj = names.map(() => new Map()); F.forEach((f, i) => { const m = adj[R[i]]; f.forEach((a, k) => { const s = m.get(a) || m.set(a, new Set()).get(a); s.add(f[(k + 1) % 3]); s.add(f[(k + 2) % 3]); }); });
const comp = names.map((_, r) => { const c = new Map(); let n = 0; for (const s of adj[r].keys()) { if (c.has(s)) continue; const st = [s]; c.set(s, n); while (st.length) { const x = st.pop(); for (const y of adj[r].get(x)) if (!c.has(y)) { c.set(y, n); st.push(y); } } n++; } return c; });
const links = names.map(() => []);
names.forEach((_, r) => { for (const m of [...rim[r]].filter(x => x < 0)) { rim[r].delete(m); const j = -m - 1, p = P[j], c = p.map(x => Math.floor(x / cell)); let other = false;
  for (let x = -1; x < 2 && !other; x++) for (let y = -1; y < 2 && !other; y++) for (let z = -1; z < 2 && !other; z++) for (const o of grid[r].get([c[0] + x, c[1] + y, c[2] + z].join()) || []) if (comp[r].get(o) !== comp[r].get(j) && Math.hypot(...[0, 1, 2].map(k => P[o][k] - p[k])) < cell) { other = true; links[r].push([comp[r].get(o), comp[r].get(j)]); break; }
  if (!other) rim[r].add(j); } });

// ---- distance to the nearest edge, as a part of the largest one in the same muscle
const W = new Map(); const info = [];
names.forEach((name, r) => { if (!r) return; const n = Math.max(-1, ...comp[r].values()) + 1, up = [...Array(n).keys()], find = a => up[a] === a ? a : (up[a] = find(up[a])); for (const [a, b] of links[r]) up[find(a)] = find(b);
  const groups = new Map(); for (const j of adj[r].keys()) { const g = find(comp[r].get(j)); (groups.get(g) || groups.set(g, []).get(g)).push(j); }
  const E = [...rim[r]];
  for (const [g, vs] of groups) { const own = E.filter(j => find(comp[r].get(j)) === g); if (!own.length) { vs.forEach(j => W.set(r * 4194304 + j, 1)); continue; } const d = vs.map(j => { let m = 1e9; const p = P[j]; for (const e of own) { const o = P[e], x = (p[0] - o[0]) ** 2 + (p[1] - o[1]) ** 2 + (p[2] - o[2]) ** 2; if (x < m) m = x; } return Math.sqrt(m); });
    const s = [...d].sort((a, b) => a - b), top = s[Math.floor((s.length - 1) * .97)] || 1; vs.forEach((j, i) => W.set(r * 4194304 + j, Math.min(1, d[i] / top))); info.push(`${name} ${vs.length} ${(top / H * 1.8 * 100).toFixed(1)}cm`); } });
// smooth over the neighbours: no visible corners of the mesh
for (let it = 0; it < 2; it++) names.forEach((_, r) => { if (!r) return; const n = new Map(); for (const [j, a] of adj[r]) { if (rim[r].has(j)) continue; let s = 0; for (const y of a) s += W.get(r * 4194304 + y); n.set(j, .5 * W.get(r * 4194304 + j) + .5 * s / a.size); } for (const [j, x] of n) W.set(r * 4194304 + j, x); });

// ---- into a texture with the coordinates of the body
const px = new Float32Array(S * S), hit = new Uint8Array(S * S);
F.forEach((f, i) => { const r = R[i]; if (!r) return; const w = f.map(j => W.get(r * 4194304 + j)), [a, b, c] = UV[i].map(([x, y]) => [x * S - .5, y * S - .5]); const D = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1]); if (Math.abs(D) < 1e-9) return;
  const x0 = Math.max(0, Math.floor(Math.min(a[0], b[0], c[0]) - 1)), x1 = Math.min(S - 1, Math.ceil(Math.max(a[0], b[0], c[0]) + 1)), y0 = Math.max(0, Math.floor(Math.min(a[1], b[1], c[1]) - 1)), y1 = Math.min(S - 1, Math.ceil(Math.max(a[1], b[1], c[1]) + 1));
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { let u = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / D, t = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / D; const inside = u >= -1e-4 && t >= -1e-4 && u + t <= 1.0001, k = y * S + x; if (!inside && (hit[k] || Math.min(u, t, 1 - u - t) < -.9)) continue; u = Math.min(1, Math.max(0, u)); t = Math.min(1 - u, Math.max(0, t)); const z = w[0] * (1 - u - t) + w[1] * u + w[2] * t; if (inside) { px[k] = z; hit[k] = 1; } else px[k] = Math.max(px[k], z); } });
const FLOOR = .34, lift = z => { const s = Math.min(1, z / .55); return FLOOR + (1 - FLOOR) * s * s * (3 - 2 * s); };   // edges keep a part of the colour, full from about half of the way on
const srgb = c => c <= .0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - .055;                 // the engine reads colour textures as sRGB
const img = await sharp(Buffer.from(Uint8Array.from(px, z => Math.round(255 * srgb(lift(z))))), { raw: { width: S, height: S, channels: 1 } }).blur(.8).jpeg({ quality: 84, mozjpeg: true }).toBuffer();
const tex = doc.createTexture('belly').setImage(new Uint8Array(img)).setMimeType('image/jpeg');
for (const m of root.listMaterials()) if (region(m.getName())) { m.setEmissiveTexture(tex); m.getEmissiveTextureInfo().setMinFilter(9987).setMagFilter(9729).setWrapS(33071).setWrapT(33071); }
if (process.env.PNG) fs.writeFileSync(process.env.PNG, await sharp(img).png().toBuffer());
await io.write(out, doc);
console.log(path.basename(out), 'faces', F.length, 'open edges', open, 'map', (img.length / 1024).toFixed(0) + ' kB', 'file', (fs.statSync(out).size / 1024).toFixed(0) + ' kB', 'was', (fs.statSync(inp).size / 1024).toFixed(0), Date.now() - t0, 'ms'); if (process.env.V) console.log(info.join('; '));
