// sheets to look at every demonstration: from the side and from the front at start, middle and end, and once as the app shows it.
// node review.mjs <out folder> [part/parts] [m|f] [id …]
import fs from 'fs'; import path from 'path'; import { start } from './lib.mjs';
const [, , out, part = '0/1', gender = 'm', ...ids] = process.argv;
const [index, parts] = part.split('/').map(Number);
const read = (f) => JSON.parse(fs.readFileSync(new URL(f, import.meta.url)));
const cols = read('./cols.json');
const W = 260, H = 260, ROWS = 6;
fs.mkdirSync(out, { recursive: true });
const s = await start('web/mview.html', W, H); const { pg } = s;
await pg.waitForFunction('window.ready');
await pg.evaluate((w, h) => boot(w, h, { bg: '#1a2130' }), W, H);
const moves = await pg.evaluate(() => Object.entries(G.data.moves).map(([id, m]) => ({ id, cyc: !!m.loop })));
const all = moves.filter((m) => !ids.length || ids.includes(m.id));
const sheets = []; for (let i = 0; i < all.length; i += ROWS) sheets.push(all.slice(i, i + ROWS));
for (const [n, sheet] of sheets.entries()) {
  if (n % parts !== index) continue;
  const data = await pg.evaluate(async (sheet, cols, W, H, gender) => {
    const k = document.createElement('canvas'); k.width = W * 7; k.height = H * sheet.length; const g = k.getContext('2d');
    g.font = 'bold 14px sans-serif';
    for (const [row, { id, cyc }] of sheet.entries()) {
      await show(id, gender === 'f' ? 'female' : 'male'); paint(cols[id] || cols['*']);
      const m = G.cur.move, times = cyc ? [0, 0.25, 0.5] : [0, 0.5, 1];
      const shots = [...times.map((t) => [t, 90, 4]), ...times.map((t) => [t, 0, 4]), [times[cyc ? 1 : 2], m.cam, m.pitch]];
      for (const [col, [t, yaw, pitch]] of shots.entries()) {
        setS(t); camera(yaw, pitch); await ground({ floor: [0.35, 0.42, 0.6, 0.16], dark: 1 }); await draw(2);
        g.drawImage(document.getElementById('c'), col * W, row * H);
      }
      g.fillStyle = '#fff'; g.fillText(`${id} ${m.name}`, 6, row * H + 16);
    }
    return k.toDataURL('image/webp', 0.9);
  }, sheet, cols, W, H, gender);
  fs.writeFileSync(path.join(out, `${gender}${String(n).padStart(2, '0')}.webp`), Buffer.from(data.split(',')[1], 'base64'));
}
console.log('part', part, 'of', sheets.length, 'sheets'); await s.close();
