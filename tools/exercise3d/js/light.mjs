// Makes a standing body lighter for the phone: fewer triangles where its surface is smooth. The borders between the
// muscles, the names, the colours and the texture stay as they are.
//   node js/light.mjs <in.glb> <out.glb> [largest error in millimetres]
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { reorder } from '@gltf-transform/functions';
import { MeshoptDecoder, MeshoptEncoder, MeshoptSimplifier } from 'meshoptimizer';

const [, , from, to, limit = '0.25'] = process.argv;
await Promise.all([MeshoptDecoder.ready, MeshoptEncoder.ready, MeshoptSimplifier.ready]);
const io = new NodeIO()
  .registerExtensions(ALL_EXTENSIONS)
  .registerDependencies({ 'meshopt.decoder': MeshoptDecoder, 'meshopt.encoder': MeshoptEncoder });
const doc = await io.read(from);

// What a wrong light direction and a shifted texture count for, compared to a wrong place in metres
const NORMAL = 0.004;
const TEXTURE = 0.6;

let before = 0;
let after = 0;
for (const mesh of doc.getRoot().listMeshes()) {
  for (const part of mesh.listPrimitives()) {
    const place = part.getAttribute('POSITION');
    const normal = part.getAttribute('NORMAL');
    const texture = part.getAttribute('TEXCOORD_0');
    const count = place.getCount();
    const places = new Float32Array(count * 3);
    const looks = new Float32Array(count * 5);
    for (let i = 0; i < count; i++) {
      places.set(place.getElement(i, []), i * 3);
      looks.set(normal.getElement(i, []), i * 5);
      looks.set(texture.getElement(i, []), i * 5 + 3);
    }
    const old = new Uint32Array(part.getIndices().getArray());
    const [triangles] = MeshoptSimplifier.simplifyWithAttributes(
      old, places, 3, looks, 5, [NORMAL, NORMAL, NORMAL, TEXTURE, TEXTURE], null, 0, limit / 1000, ['LockBorder', 'ErrorAbsolute'],
    );
    before += old.length / 3;
    after += triangles.length / 3;

    // Only the corners that are left
    const [remap, left] = MeshoptSimplifier.compactMesh(triangles);
    part.getIndices().setArray(left > 65534 ? triangles : new Uint16Array(triangles));
    for (const name of part.listSemantics()) {
      const attribute = part.getAttribute(name);
      const size = attribute.getElementSize();
      const all = attribute.getArray();
      const kept = new all.constructor(left * size);
      for (let i = 0; i < count; i++) {
        if (remap[i] !== 0xffffffff) for (let k = 0; k < size; k++) kept[remap[i] * size + k] = all[i * size + k];
      }
      attribute.setArray(kept);
    }
  }
}
await doc.transform(reorder({ encoder: MeshoptEncoder, target: 'performance' }));
await io.write(to, doc);
console.log(`${from}: ${before} -> ${after} triangles`);
