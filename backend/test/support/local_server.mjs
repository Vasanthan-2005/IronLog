// Backend for the app's end-to-end tests. Unlike src/server.mjs it never reads .env,
// and it refuses any database that is not on this computer.
//   GET  /__test/records?userId=  what is really stored, read past the app's API
//   POST /__test/fail?count=      answer the next N requests with 503
//   POST /__test/lose?userId=&type=  delete stored records, as a data loss would
import http from 'node:http';
import { MongoClient } from 'mongodb';
import { connectCloudStore, createResilientCloudStore } from '../../src/cloud_store.mjs';
import { createNutritionBackendServer } from '../../src/server.mjs';

const mongoUri = process.env.TEST_MONGODB_URI || '';
if (!/^mongodb:\/\/(127\.0\.0\.1|localhost)[:/]/.test(mongoUri)) {
  console.error('TEST_MONGODB_URI must point to a MongoDB on this computer.');
  process.exit(2);
}
const dbName = `ironlog_e2e_${process.pid}_${Date.now()}`;
const store = await connectCloudStore({ mongoUri, dbName });
if (!store.isMongo) throw new Error('Not connected to MongoDB.');
const client = await new MongoClient(mongoUri).connect();
const db = client.db(dbName);

const app = createNutritionBackendServer({
  // Wrapped as in src/server.mjs, so that the app is tested with what really runs.
  cloudStore: await createResilientCloudStore({ connectFn: async () => store, retryIntervalMs: 0 }),
  jwtSecret: 'test-user-secret-0123456789abcdef',
  adminJwtSecret: 'test-admin-secret-0123456789abcdef',
  clientAppToken: '',
});

const COLLECTIONS = ['workouts', 'workout_sets', 'exercises', 'food_entries', 'body_measurements', 'user_records', 'progress_photo_files'];
let failuresLeft = 0;

const front = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  const reply = (status, body) => res.writeHead(status, { 'Content-Type': 'application/json' }).end(JSON.stringify(body));
  if (url.pathname === '/__test/fail') {
    failuresLeft = Number(url.searchParams.get('count'));
    return reply(200, {});
  }
  if (url.pathname === '/__test/lose') {
    const r = await db.collection('user_records').deleteMany({
      userId: url.searchParams.get('userId'), entityType: url.searchParams.get('type'),
    });
    return reply(200, { deleted: r.deletedCount });
  }
  if (url.pathname === '/__test/records') {
    const userId = url.searchParams.get('userId');
    const out = { users: await db.collection('users').find({ userId }, { projection: { passwordHash: 0 } }).toArray() };
    for (const name of COLLECTIONS) {
      out[name] = await db.collection(name).find({ userId }, { projection: { data: 0 } }).toArray();
    }
    return reply(200, out);
  }
  if (failuresLeft > 0) {
    failuresLeft--;
    req.resume();
    return reply(503, { error: { message: 'Temporarily unavailable.' } });
  }
  app.emit('request', req, res);
});
front.listen(0, '127.0.0.1', () => console.log(`READY ${front.address().port}`));

// Ends with the test run: its input closes when the tests stop.
process.stdin.resume();
process.stdin.on('end', async () => {
  await db.dropDatabase().catch(() => {});
  process.exit(0);
});
