// Everything a user has must come back from the cloud alone, and only to that user.
// Runs on the in-memory store, and also on a real MongoDB when TEST_MONGODB_URI is set.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createNutritionBackendServer } from '../src/server.mjs';
import { connectCloudStore, createInMemoryCloudStore } from '../src/cloud_store.mjs';

const stores = [['memory', async () => createInMemoryCloudStore()]];
if (process.env.TEST_MONGODB_URI) {
  const mongoUri = process.env.TEST_MONGODB_URI;
  // These tests write: only ever to a database on this computer.
  assert.match(mongoUri, /^mongodb:\/\/(127\.0\.0\.1|localhost)[:/]/);
  stores.push(['mongodb', async () => {
    const store = await connectCloudStore({ mongoUri, dbName: `ironlog_test_${Date.now()}` });
    assert.equal(store.isMongo, true);
    return store;
  }]);
}

const rec = (entityType, entityId, updatedAtMs, payload, operation = 'upsert') => ({
  queueId: `${entityType}::${entityId}`, entityType, entityId, operation, updatedAtMs, payload,
});

async function start(makeStore) {
  const store = await makeStore();
  const server = createNutritionBackendServer({
    cloudStore: store, jwtSecret: 'test-user-secret-0123456789abcdef', adminJwtSecret: 'test-admin-secret-0123456789abcdef', clientAppToken: '',
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const newUser = async () => {
    const res = await fetch(`${base}/api/v1/auth/register`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: `u${Math.random()}@x.io`, password: 'secret123', displayName: 'U' }),
    });
    const auth = { Authorization: `Bearer ${(await res.json()).accessToken}` };
    const json = async (path, init = {}) => {
      const r = await fetch(base + path, { ...init, headers: { ...auth, ...init.headers } });
      return { status: r.status, json: await r.json().catch(() => null) };
    };
    return {
      push: async (records) => (await json('/api/v1/sync/push', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ syncBatchId: `b${Math.random()}`, records }),
      })).json,
      pull: async (since = 0) => (await json(`/api/v1/sync/pull?sinceMs=${since}`)).json,
      inventory: async () => (await json('/api/v1/sync/inventory')).json,
      putPhoto: (id, body, type = 'image/jpeg') => json(`/api/v1/sync/photos/${id}`, { method: 'PUT', headers: { 'Content-Type': type }, body }),
      getPhoto: (id) => fetch(`${base}/api/v1/sync/photos/${id}`, { headers: auth }),
    };
  };
  return { store, newUser, close: async () => { await new Promise((r) => server.close(r)); await store.close(); } };
}

for (const [name, makeStore] of stores) {
  const it = (title, fn) => test(`[${name}] ${title}`, async () => {
    const t = await start(makeStore);
    try { await fn(t); } finally { await t.close(); }
  });

  it('every record type is stored, listed in the inventory and restored', async ({ newUser }) => {
    const u = await newUser();
    const activity = { id: 'a1', kind: 'sport', activityType: 'badminton', name: 'Badminton', durationSeconds: 3600, calories: 420 };
    const types = ['activity', 'custom_food', 'exercise_note', 'exercise_pref', 'progress_photo', 'routine', 'routine_folder', 'workout_split'];
    const res = await u.push([
      ...types.map((t) => rec(t, 'a1', 1000, t === 'activity' ? { ...activity, mappedUserId: 'usr_x' } : { id: 'a1', name: t })),
      rec('exercise', 'ex1', 1000, { name: 'My Curl', details: { instructions: 'Slowly', archivedAtMs: null } }),
      rec('workout', 'w1', 1000, {
        name: 'Push', startedAtMs: 900, exercises: [], tagIds: ['tag-push'],
        warmupActivities: [{ id: 'p2', name: 'Bike', durationSeconds: 300, sortOrder: 1 }, { id: 'p1', name: 'Row', durationSeconds: 120, sortOrder: 0 }],
        cooldownActivities: [{ id: 'p3', name: 'Stretch', durationSeconds: 240, sortOrder: 0 }],
      }),
    ]);
    assert.equal(res.ackedIds.length, types.length + 2);
    assert.deepEqual(res.failed, []);
    const snap = await u.pull();
    assert.deepEqual(snap.records.map((r) => r.entityType).sort(), types);
    assert.deepEqual(snap.records.find((r) => r.entityType === 'activity').payload, activity, 'the exact record, without the queue owner');
    assert.equal(snap.exercises[0].details.instructions, 'Slowly');
    assert.deepEqual(snap.workouts[0].warmupActivities.map((a) => a.name), ['Row', 'Bike']);
    assert.deepEqual(snap.workouts[0].cooldownActivities.map((a) => a.name), ['Stretch']);
    assert.deepEqual(snap.workouts[0].tagIds, ['tag-push']);
    const inv = await u.inventory();
    assert.equal(Object.keys(inv.items).length, types.length + 2);
    assert.equal(inv.items['workout::w1'], 1000);
  });

  it('warm-up and cool-down are edited and emptied independently; an old app version keeps them', async ({ newUser }) => {
    const u = await newUser();
    const act = (id) => [{ id, name: id, durationSeconds: 60, sortOrder: 0 }];
    await u.push([rec('workout', 'w', 1000, { name: 'W', warmupActivities: act('warm'), cooldownActivities: act('cool') })]);
    await u.push([rec('workout', 'w', 2000, { name: 'Renamed by an old version' })]);
    let w = (await u.pull()).workouts[0];
    assert.deepEqual([w.warmupActivities[0].id, w.cooldownActivities[0].id], ['warm', 'cool']);
    await u.push([rec('workout', 'w', 3000, { name: 'W', warmupActivities: [], cooldownActivities: act('cool') })]);
    w = (await u.pull()).workouts[0];
    assert.deepEqual([w.warmupActivities.length, w.cooldownActivities.length], [0, 1]);
  });

  it('updates, deletions and repeats: newest wins, deleted stays deleted, nothing is duplicated', async ({ newUser }) => {
    const u = await newUser();
    for (let i = 0; i < 3; i++) await u.push([rec('activity', 'r', 1000, { name: 'Run' })]);
    await u.push([rec('activity', 'r', 3000, { name: 'Long run' })]);
    await u.push([rec('activity', 'r', 2000, { name: 'Stale edit' })]);
    let snap = await u.pull();
    assert.deepEqual(snap.records.map((r) => r.payload.name), ['Long run']);
    await u.push([rec('activity', 'r', 4000, {}, 'delete')]);
    await u.push([rec('activity', 'r', 3500, { name: 'Late edit from another phone' })]);
    snap = await u.pull();
    assert.equal(snap.records.length, 0);
    assert.ok(snap.tombstones.some((t) => t.id === 'activity::r'));
    assert.equal((await u.inventory()).items['activity::r'], undefined);
  });

  it('an incremental pull returns only later changes, whatever the phone clock says', async ({ newUser, store }) => {
    const u = await newUser();
    await u.push([rec('routine', 'old', 1000, { name: 'Old' })]);
    // Make the first record older than the overlap, as it would be in real use.
    for (const col of Object.values(store.c)) {
      for (const d of await col.findMany({ id: 'routine::old' })) await col.upsertOne({ userId: d.userId, id: d.id }, { ...d, syncedAtMs: Date.now() - 3600_000 });
    }
    const { cursorMs } = await u.pull();
    await u.push([rec('routine', 'new', 5, { name: 'From a phone whose clock is wrong' })]);
    assert.deepEqual((await u.pull(cursorMs)).records.map((r) => r.entityId), ['new']);
    assert.equal((await u.pull()).records.length, 2);
  });

  it('accounts never see each other, even with identical ids', async ({ newUser }) => {
    const [a, b] = [await newUser(), await newUser()];
    await a.push([rec('activity', 'same', 1000, { name: 'A' })]);
    await b.push([rec('activity', 'same', 1000, { name: 'B' })]);
    await a.putPhoto('ph', Buffer.from('private'));
    assert.deepEqual((await a.pull()).records.map((r) => r.payload.name), ['A']);
    await b.push([rec('activity', 'same', 2000, {}, 'delete')]);
    assert.equal((await a.pull()).records.length, 1, "deleting B's record leaves A's");
    assert.equal((await b.getPhoto('ph')).status, 404);
  });

  it('photos are stored byte for byte and removed with their record', async ({ newUser }) => {
    const u = await newUser();
    const bytes = Buffer.from(Array.from({ length: 70_000 }, (_, i) => i % 256));
    await u.push([rec('progress_photo', 'p1', 1000, { id: 'p1' })]);
    const put = await u.putPhoto('p1', bytes);
    assert.equal(put.json.sizeBytes, bytes.length, JSON.stringify(put));
    assert.deepEqual((await u.inventory()).photoFiles, ['p1']);
    assert.ok(Buffer.from(await (await u.getPhoto('p1')).arrayBuffer()).equals(bytes));
    assert.equal((await u.putPhoto('p1', bytes, 'text/html')).status, 415);
    assert.equal((await u.putPhoto('p1', Buffer.alloc(12 * 1024 * 1024 + 1))).status, 413);
    await u.push([rec('progress_photo', 'p1', 2000, {}, 'delete')]);
    assert.equal((await u.getPhoto('p1')).status, 404);
  });

  it('a record type the server does not know is reported, never acknowledged', async ({ newUser }) => {
    const u = await newUser();
    const res = await u.push([rec('hologram', 'h', 1000, {}), rec('activity', 'ok', 1000, { name: 'x' })]);
    assert.deepEqual(res.ackedIds, ['activity::ok']);
    assert.equal(res.failed[0].queueId, 'hologram::h');
  });
}
