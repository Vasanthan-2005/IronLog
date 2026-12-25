// raises the waistline of the male athlete's shorts: faces of the skin below the new line become fabric, faces on the line are cut.
// With the old, lower line a deep bend at the hip (deadlift, wrist curl) showed skin in the fold beside the hip.
//   node js/waist.mjs <in.glb> <out.glb>     (once, on the file as it comes from body/export.py and js/belly.mjs)
import path from 'path'; import { createRequire } from 'module'; import { pathToFileURL } from 'url';
const base = path.resolve(import.meta.dirname, '..'), req = createRequire(pathToFileURL(base + '/x.js')), im = n => import(pathToFileURL(req.resolve(n)).href);
const { NodeIO } = await im('@gltf-transform/core'); const { ALL_EXTENSIONS } = await im('@gltf-transform/extensions');
const { MeshoptEncoder, MeshoptDecoder } = await im('meshoptimizer'); await MeshoptEncoder.ready; await MeshoptDecoder.ready;
const sharp = (await im('sharp')).default; const [, , inp, out] = process.argv;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.encoder': MeshoptEncoder, 'meshopt.decoder': MeshoptDecoder });
const doc = await io.read(inp), root = doc.getRoot(), buffer = root.listBuffers()[0];
const node = root.listNodes().find(n => n.getMesh()?.getName() === 'body'), M = node.getWorldMatrix();
const prims = new Map(node.getMesh().listPrimitives().map(p => [p.getMaterial().getName(), p]));

// height of the line around the body (body from -1 to 1): lowest in front, higher at the sides and at the back
const smooth = t => { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t); };
const line = (x, z) => .150 + .036 * Math.max(smooth((-.13 - z) / .08), smooth((Math.abs(x) - .05) / .10));
const FLOOR = -.02, WIDE = .24;                      // only around the waist, never the hands

const NAMES = ['POSITION', 'NORMAL', 'TEXCOORD_0', 'JOINTS_0', 'WEIGHTS_0'];
const read = p => { const n = p.getAttribute('POSITION').getCount(), at = Object.fromEntries(NAMES.map(k => [k, p.getAttribute(k)]));
  const V = []; for (let i = 0; i < n; i++) { const v = {}; for (const k of NAMES) v[k] = at[k].getElement(i, []); V.push(v); }
  return { V, I: [...p.getIndices().getArray()] }; };
const world = v => { const p = v.POSITION; return [0, 1, 2].map(k => M[k] * p[0] + M[4 + k] * p[1] + M[8 + k] * p[2] + M[12 + k]); };
const above = v => { const [x, y, z] = world(v); return y - line(x, z); };
const mix = (a, b, t) => { const l = (k) => a[k].map((q, i) => q + (b[k][i] - q) * t); const n = l('NORMAL'), len = Math.hypot(...n) || 1, w = new Map();
  a.JOINTS_0.forEach((j, i) => w.set(j, (w.get(j) || 0) + a.WEIGHTS_0[i] * (1 - t))); b.JOINTS_0.forEach((j, i) => w.set(j, (w.get(j) || 0) + b.WEIGHTS_0[i] * t));
  const top = [...w].filter(([, x]) => x > 0).sort((p, q) => q[1] - p[1]).slice(0, 4); while (top.length < 4) top.push([0, 0]); const sum = top.reduce((s, [, x]) => s + x, 0);
  return { POSITION: l('POSITION'), NORMAL: n.map(q => q / len), TEXCOORD_0: l('TEXCOORD_0'), JOINTS_0: top.map(([j]) => j), WEIGHTS_0: top.map(([, x]) => x / sum) }; };
const mesh = () => ({ V: [], I: [], at: new Map() });
const add = (m, v) => { let i = m.at.get(v); if (i === undefined) { i = m.V.length; m.V.push(v); m.at.set(v, i); } m.I.push(i); };
let moved = 0, cut = 0;
const fabric = new Map();
for (const [name, p] of prims) {
  const region = /^muscle_mat_(.+)$/.exec(name)?.[1] ?? (name === 'body_mat_base' ? 'base' : null); if (!region) continue;
  const { V, I } = read(p), W = V.map(world), D = V.map(above), near = W.map(([x, y]) => y > FLOOR && Math.abs(x) < WIDE), keep = mesh(), cloth = mesh(), mids = new Map();
  const middle = (a, b) => { const k = a < b ? a * 65536 + b : b * 65536 + a; if (!mids.has(k)) mids.set(k, mix(V[Math.min(a, b)], V[Math.max(a, b)], D[Math.min(a, b)] / (D[Math.min(a, b)] - D[Math.max(a, b)]))); return mids.get(k); };
  const was = moved + cut;
  for (let i = 0; i < I.length; i += 3) { const f = [I[i], I[i + 1], I[i + 2]];
    const under = f.filter(k => D[k] < 0).length;
    if (!f.every(k => near[k]) || under === 0) { f.forEach(k => add(keep, V[k])); continue; }
    if (under === 3) { f.forEach(k => add(cloth, V[k])); moved++; continue; }
    cut++; let r = 0; while ((D[f[r]] < 0) === (D[f[(r + 1) % 3]] < 0) || (D[f[r]] < 0) === (D[f[(r + 2) % 3]] < 0)) r++;   // the corner that is alone on its side
    const a = f[r], b = f[(r + 1) % 3], c = f[(r + 2) % 3], ab = middle(a, b), ac = middle(a, c), one = D[a] < 0 ? cloth : keep, two = D[a] < 0 ? keep : cloth;
    [V[a], ab, ac].forEach(v => add(one, v)); [ab, V[b], V[c], ab, V[c], ac].forEach(v => add(two, v)); }
  if (moved + cut === was) continue;
  const own = 'cloth_mat_' + region, to = prims.has(own) ? own : 'cloth_mat_base', m = fabric.get(to);   // a tip of a muscle without fabric of its own: plain
  if (m) { const n = m.V.length; m.V.push(...cloth.V); m.I.push(...cloth.I.map(i => i + n)); } else fabric.set(to, cloth);
  store(p, keep);
}
for (const [name, m] of fabric) { const p = prims.get(name), o = read(p), n = o.V.length; store(p, { V: [...o.V, ...m.V], I: [...o.I, ...m.I.map(i => i + n)] }); }

function store(p, m) {
  for (const k of NAMES) { const a = p.getAttribute(k), T = a.getArray().constructor, b = doc.createAccessor().setType(a.getType()).setBuffer(buffer).setNormalized(a.getNormalized()).setArray(new T(m.V.length * a.getElementSize()));
    m.V.forEach((v, i) => { let e = v[k]; if (k === 'WEIGHTS_0') { const q = e.map(x => Math.round(x * 255)); q[0] += 255 - q.reduce((s, x) => s + x, 0); e = q.map(x => x / 255); } b.setElement(i, e); });
    p.setAttribute(k, b); if (!a.listParents().some(q => q.propertyType === 'Primitive')) a.dispose(); }
  const a = p.getIndices(); p.setIndices(doc.createAccessor().setType('SCALAR').setBuffer(buffer).setArray(new Uint16Array(m.I))); if (!a.listParents().some(q => q.propertyType === 'Primitive')) a.dispose();
}

// ---- the fabric is painted in the picture of the surface: plain fabric over the old hem and the new part, and a new hem
const OLD = .078, HEM = .024, tex = prims.get('cloth_mat_base').getMaterial().getBaseColorTexture(), { data, info: { width: w, height: h } } = await sharp(tex.getImage()).removeAlpha().raw().toBuffer({ resolveWithObject: true });
const spots = [], seen = new Uint8Array(w * h), sum = [0, 0, 0]; let count = 0;
for (const [name, p] of prims) { if (!name.startsWith('cloth_')) continue; const { V, I } = read(p), W = V.map(world);
  for (let i = 0; i < I.length; i += 3) { const f = [I[i], I[i + 1], I[i + 2]], q = f.map(k => W[k]); if (Math.max(...q.map(v => v[1])) < OLD - .09) continue;
    const [a, b, c] = f.map(k => V[k].TEXCOORD_0).map(([x, y]) => [x * w - .5, y * h - .5]), D = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1]); if (Math.abs(D) < 1e-9) continue;
    const box = k => [Math.max(0, Math.floor(Math.min(a[k], b[k], c[k]) - 2)), Math.min((k ? h : w) - 1, Math.ceil(Math.max(a[k], b[k], c[k]) + 2))], [x0, x1] = box(0), [y0, y1] = box(1);
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { const u = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / D, t = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / D, k = y * w + x, inside = u >= -1e-3 && t >= -1e-3 && u + t <= 1.001;
      if (!inside && (seen[k] || Math.hypot(Math.min(0, u) * Math.hypot(b[0] - a[0], b[1] - a[1]), Math.min(0, t) * Math.hypot(c[0] - a[0], c[1] - a[1])) > 1.6 || u + t > 1 + 1.6 / Math.max(1, Math.hypot(b[0] - c[0], b[1] - c[1])))) continue;
      const s = [0, 1, 2].map(k => q[0][k] + u * (q[1][k] - q[0][k]) + t * (q[2][k] - q[0][k])); if (inside) seen[k] = 1;
      if (s[1] > OLD - .012) spots.push([k, s]); else if (inside && s[1] > OLD - .09 && Math.abs(s[0]) > .1) { for (let e = 0; e < 3; e++) sum[e] += data[3 * k + e]; count++; } } } }
const plain = sum.map(x => x / count), noise = k => { let q = Math.imul(k ^ 0x9e3779b9, 0x85ebca6b); q ^= q >>> 13; return ((q >>> 0) % 1000) / 1000 - .5; };
for (const [k, [x, y, z]] of spots) { const d = line(x, z) - y, seam = Math.exp(-(((d - HEM) / .0016) ** 2)), edge = Math.exp(-((Math.max(0, d) / .003) ** 2)), v = 1 - .38 * seam - .15 * edge + .05 * noise(k), g = smooth((y - OLD + .012) / .012);
  for (let e = 0; e < 3; e++) data[3 * k + e] = Math.round(data[3 * k + e] * (1 - g) + Math.min(255, plain[e] * v) * g); }
tex.setImage(new Uint8Array(await sharp(data, { raw: { width: w, height: h, channels: 3 } }).jpeg({ quality: 90, mozjpeg: true }).toBuffer())).setMimeType('image/jpeg');
await io.write(out, doc); console.log('picture', w, h, 'spots', spots.length, 'fabric', plain.map(x => x.toFixed(0)).join()); console.log(path.basename(out), 'faces moved', moved, 'cut', cut, [...fabric].map(([n, m]) => n.slice(10) + ' ' + m.I.length / 3).join(', '));
