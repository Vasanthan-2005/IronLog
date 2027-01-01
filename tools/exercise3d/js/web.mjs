// Makes the small copy of a standing body for the MYVERSE website: one mesh and one picture, both plain enough for a
// browser to unpack by itself. Every corner knows its muscle group.
//   node js/web.mjs <in.glb> <folder> <name> [largest error in millimetres]
import { mkdirSync, writeFileSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder, MeshoptEncoder, MeshoptSimplifier } from 'meshoptimizer';
import sharp from 'sharp';

const [, , from, folder, name, limit = '0.6'] = process.argv;
await Promise.all([MeshoptDecoder.ready, MeshoptEncoder.ready, MeshoptSimplifier.ready]);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const root = (await io.read(from)).getRoot();

// The muscle groups IronLog counts sets for. 0 is everything else.
const GROUPS = {
  chest: /^chest/, back: /^(traps|lats|lower-back)/, shoulders: /(deltoid|rotator-cuff)/, biceps: /^(biceps|brachialis)/, triceps: /^triceps/,
  forearms: /^forearm/, quadriceps: /^(quadriceps|adductors)/, hamstrings: /^hamstrings/, glutes: /^gluteus/, calves: /^(gastrocnemius|soleus|tibialis)/,
  core: /^(rectus-abdominis|obliques)/,
};
const ids = Object.keys(GROUPS);
const groupOf = (node) => {
  const region = /^region-(.+)-(?:left|right)$/.exec(node)?.[1];
  if (!region) return 0;
  const i = ids.findIndex((id) => GROUPS[id].test(region));
  if (i < 0) throw new Error(`No muscle group for ${node}`);
  return i + 1;
};

// One picture: the surface at the top, hair and eyes below it
const SIDE = 1536;
const PLACES = { hair: [0, SIDE, 512], eyes: [512, SIDE, 256] };
const small = root.listTextures().filter((t) => PLACES[t.getName()]);
const height = SIDE + (small.length ? 512 : 0);
const spotOf = (texture) => PLACES[texture?.getName()] ?? [0, 0, SIDE];
const surface = root.listTextures().find((t) => /surface/.test(t.getName()));
const picture = await sharp({ create: { width: SIDE, height, channels: 4, background: { r: 128, g: 128, b: 128, alpha: 1 } } })
  .composite(await Promise.all([surface, ...small].map(async (t) => {
    const [left, top, side] = spotOf(t);
    return { input: await sharp(t.getImage()).ensureAlpha().resize(side, side, { kernel: 'lanczos3' }).png().toBuffer(), left, top, blend: 'over' };
  })))
  .flatten({ background: '#808080' })
  .webp({ quality: 74, effort: 6 })
  .toBuffer();

const corners = []; // [x, y, z, nx, ny, nz, u, v, group]
const triangles = [];
let before = 0;
for (const node of root.listNodes()) {
  const mesh = node.getMesh();
  if (!mesh) continue;
  const group = groupOf(node.getName());
  const m = node.getWorldMatrix();
  for (const part of mesh.listPrimitives()) {
    const [place, normal, texture] = ['POSITION', 'NORMAL', 'TEXCOORD_0'].map((s) => part.getAttribute(s));
    const [left, top, side] = spotOf(part.getMaterial().getBaseColorTexture());
    const count = place.getCount();
    const places = new Float32Array(count * 3);
    const looks = new Float32Array(count * 5);
    for (let i = 0; i < count; i++) {
      const [x, y, z] = place.getElement(i, []);
      for (let k = 0; k < 3; k++) places[i * 3 + k] = m[k] * x + m[4 + k] * y + m[8 + k] * z + m[12 + k];
      const n = normal.getElement(i, []);
      const turned = [0, 1, 2].map((k) => m[k] * n[0] + m[4 + k] * n[1] + m[8 + k] * n[2]);
      const length = Math.hypot(...turned) || 1;
      const [u, v] = texture.getElement(i, []);
      looks.set([...turned.map((c) => c / length), (left + u * side) / SIDE, (top + v * side) / height], i * 5);
    }
    const old = new Uint32Array(part.getIndices().getArray());
    before += old.length / 3;
    const [kept] = MeshoptSimplifier.simplifyWithAttributes(old, places, 3, looks, 5, [0.004, 0.004, 0.004, 0.6, 0.6], null, 0, limit / 1000, ['LockBorder', 'ErrorAbsolute']);
    const at = new Map();
    for (const i of kept) {
      if (!at.has(i)) {
        at.set(i, corners.length);
        corners.push([...places.subarray(i * 3, i * 3 + 3), ...looks.subarray(i * 5, i * 5 + 5), group]);
      }
      triangles.push(at.get(i));
    }
  }
}

const [remap, unique] = MeshoptEncoder.reorderMesh(new Uint32Array(triangles), true, true);
if (unique > 65535) throw new Error(`${unique} corners are too many for short numbers`);
const index = Uint32Array.from(triangles, (i) => remap[i]);
const ordered = new Array(unique);
corners.forEach((c, i) => { if (remap[i] !== 0xffffffff) ordered[remap[i]] = c; });

const min = [0, 1, 2].map((k) => Math.min(...ordered.map((c) => c[k])));
const size = Math.max(...[0, 1, 2].map((k) => Math.max(...ordered.map((c) => c[k])) - min[k]));

// Every row holds one value of all corners as the difference to the corner before, low bytes first: gzip likes that.
const rows = [
  ...[0, 1, 2].map((k) => ordered.map((c) => Math.round(((c[k] - min[k]) / size) * 65535))),
  ...[3, 4, 5].map((k) => ordered.map((c) => Math.round(c[k] * 127) & 255)),
  ...[6, 7].map((k) => ordered.map((c) => Math.round(Math.min(1, Math.max(0, c[k])) * 65535))),
  ordered.map((c) => c[8]),
  index,
];
const packed = rows.map((row) => {
  const bytes = new Uint8Array(row.length * 2);
  let last = 0;
  row.forEach((value, i) => {
    const step = (value - last) & 0xffff;
    last = value;
    bytes[i] = step & 255;
    bytes[row.length + i] = step >> 8;
  });
  return bytes;
});
const head = Buffer.alloc(24);
[unique, index.length].forEach((n, i) => head.writeUInt32LE(n, i * 4));
[...min, size].forEach((n, i) => head.writeFloatLE(n, 8 + i * 4));
const file = gzipSync(Buffer.concat([head, ...packed]), { level: 9 });

mkdirSync(folder, { recursive: true });
writeFileSync(`${folder}/${name}.bin`, file);
writeFileSync(`${folder}/${name}.webp`, picture);
console.log(`${name}: ${before} -> ${index.length / 3} triangles, ${unique} corners, ${(file.length / 1024).toFixed(0)} KB + picture ${(picture.length / 1024).toFixed(0)} KB, groups ${ids.join(' ')}`);
