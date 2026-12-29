// Everything a user has must come back from the cloud alone, and only to that user.
// Runs on the in-memory store, and also on a real MongoDB when TEST_MONGODB_URI is set.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createNutritionBackendServer } from '../src/server.mjs';
import { connectCloudStore, createInMemoryCloudStore, createResilientCloudStore } from '../src/cloud_store.mjs';

const stores = [
  ['memory', async () => createInMemoryCloudStore()],
  // What server.mjs really runs on: it only has the methods that it passes on. The tests look into the store behind it.
  ['resilient', async () => {
    const store = createInMemoryCloudStore();
    return [store, await createResilientCloudStore({ connectFn: async () => store, retryIntervalMs: 0 })];
  }],
];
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
  const made = await makeStore();
  const [store, cloudStore] = Array.isArray(made) ? made : [made, made];
  const server = createNutritionBackendServer({
    cloudStore, jwtSecret: 'test-user-secret-0123456789abcdef', adminJwtSecret: 'test-admin-secret-0123456789abcdef', clientAppToken: '',
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const newUser = async () => {
    const res = await fetch(`${base}/api/v1/auth/register`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: `u${Math.random()}@x.io`, password: 'secret123', displayName: 'U' }),
    });
    const account = await res.json();
    const auth = { Authorization: `Bearer ${account.accessToken}` };
    const json = async (path, init = {}) => {
      const r = await fetch(base + path, { ...init, headers: { ...auth, ...init.headers } });
      return { status: r.status, json: await r.json().catch(() => null) };
    };
    return {
      id: account.user.userId,
      push: async (records) => (await json('/api/v1/sync/push', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ syncBatchId: `b${Math.random()}`, records }),
      })).json,
      pull: async (since = 0) => (await json(`/api/v1/sync/pull?sinceMs=${since}`)).json,
      inventory: async () => (await json('/api/v1/sync/inventory')).json,
      putPhoto: (id, body, type = 'image/jpeg') => json(`/api/v1/sync/photos/${id}`, { method: 'PUT', headers: { 'Content-Type': type }, body }),
      getPhoto: (id) => fetch(`${base}/api/v1/sync/photos/${id}`, { headers: auth }),
    };
  };
  return { store, newUser, close: async () => { await new Promise((r) => server.close(r)); await cloudStore.close(); } };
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

  // The rows of the app's activity table, as an old and as the current version send them.
  const oldRow = (change = {}) => ({
    id: 'a', kind: 'cardio', activity_type: 'running', name: 'Running', started_at_ms: 900, date_key: '2026-12-20',
    duration_seconds: 1800, distance_meters: 5000, calories_kcal: null, avg_heart_rate_bpm: null, steps: null, notes: '',
    created_at_ms: 900, updated_at_ms: 1000, ...change,
  });
  const newRow = (change = {}) => ({
    ...oldRow(), date_only: 0, elevation_gain_mm: null, pool_length_mm: null, laps: null, cadence_per_minute: null,
    max_heart_rate_bpm: null, ...change,
  });
  const stored = async (u) => (await u.pull()).records.find((r) => r.entityType === 'activity').payload;

  it('the details of an activity are stored as sent, and can be changed and cleared', async ({ newUser }) => {
    const u = await newUser();
    const run = newRow({
      activity_type: 'trail_running', name: 'Hill', date_only: 1, elevation_gain_mm: 640_000, avg_heart_rate_bpm: 151,
      max_heart_rate_bpm: 178, cadence_per_minute: 170,
    });
    await u.push([rec('activity', 'a', 1000, run)]);
    assert.deepEqual(await stored(u), run);
    const swim = newRow({ activity_type: 'pool_swimming', name: 'Swim', distance_meters: 1000, pool_length_mm: 25_000, laps: 40 });
    await u.push([rec('activity', 'a', 2000, swim)]);
    assert.deepEqual(await stored(u), swim, 'what the app cleared is gone');
  });

  it('an old app version changes an activity without losing what it does not know', async ({ newUser }) => {
    const u = await newUser();
    await u.push([rec('activity', 'a', 1000, newRow({
      activity_type: 'trail_running', name: 'Hill', date_only: 1, elevation_gain_mm: 640_000, avg_heart_rate_bpm: 151,
      max_heart_rate_bpm: 178, steps: 9000,
    }))]);
    // It shows the activity as "Other Cardio" and has no place for the rest.
    await u.push([rec('activity', 'a', 2000, oldRow({ activity_type: 'other_cardio', name: 'Hill', duration_seconds: 2400, notes: 'Windy' }))]);
    const row = await stored(u);
    assert.deepEqual([row.activity_type, row.duration_seconds, row.notes], ['trail_running', 2400, 'Windy']);
    assert.deepEqual([row.elevation_gain_mm, row.avg_heart_rate_bpm, row.max_heart_rate_bpm, row.steps, row.date_only], [640_000, 151, 178, 9000, 1]);
    // Choosing another activity there still counts.
    await u.push([rec('activity', 'a', 3000, oldRow({ activity_type: 'hiking', name: 'Hiking', distance_meters: 4000 }))]);
    assert.deepEqual([(await stored(u)).activity_type, (await stored(u)).distance_meters], ['hiking', 4000]);
  });

  it('between old app versions a value can still be cleared', async ({ newUser }) => {
    const u = await newUser();
    await u.push([rec('activity', 'a', 1000, oldRow({ calories_kcal: 300 }))]);
    await u.push([rec('activity', 'a', 2000, oldRow())]);
    assert.deepEqual(await stored(u), oldRow());
  });

  it('a row from before the update that was edited before the next sync keeps the details', async ({ newUser }) => {
    const u = await newUser();
    await u.push([rec('activity', 'a', 1000, newRow({ elevation_gain_mm: 120_000, max_heart_rate_bpm: 180, calories_kcal: 300 }))]);
    await u.push([rec('activity', 'a', 2000, newRow({ date_only: null, notes: 'Edited offline' }))]);
    const row = await stored(u);
    assert.deepEqual([row.elevation_gain_mm, row.max_heart_rate_bpm, row.date_only, row.notes], [120_000, 180, 0, 'Edited offline']);
    assert.equal(row.calories_kcal, null, 'this version does know calories: they were cleared');
  });

  it('a deleted record of any kind leaves its collection; its tombstone keeps a copy', async ({ newUser, store }) => {
    const [u, other] = [await newUser(), await newUser()];
    const generic = ['activity', 'custom_food', 'exercise_note', 'exercise_pref', 'progress_photo', 'routine', 'routine_folder', 'workout_split'];
    const day = '2026-12-19';
    const measuredAtMs = Date.parse(`${day}T06:00:00Z`);
    const set = (id) => ({ id, reps: 5, weightGrams: 60_000, isCompleted: true, sortOrder: 0 });
    const all = (at) => [
      ...generic.map((t) => rec(t, 'x', at, { id: 'x', name: `my ${t}` })),
      rec('exercise', 'ex', at, { name: 'My Curl', equipment: 'cable' }),
      rec('workout', 'w', at, { name: 'Push', startedAtMs: 900, localDateKey: day, exercises: [{ id: 'we', exerciseId: 'ex', sets: [set('s1'), set('s2')] }] }),
      rec('food_entry', 'f', at, { loggedDateKey: day, loggedAtMs: 900, foodName: 'Rice', caloriesKcal: 200 }),
      rec('body_measurement', 'm', at, { measuredAtMs, bodyWeightGrams: 80_000, notes: 'morning' }),
      rec('daily_activity', day, at, { dateKey: day, bodyWeightGrams: 80_000, notes: 'morning' }),
    ];
    const collections = ['workouts', 'workout_sets', 'exercises', 'food_entries', 'body_measurements', 'user_records'];
    const stored = async (user) => (await Promise.all(collections.map((c) => store.c[c].findMany({ userId: user.id })))).flat().length;
    const copies = async () => Object.fromEntries((await store.c.deleted_tombstones.findMany({ userId: u.id })).map((t) => [t.id, t.snapshot]));
    await other.push(all(1000));
    assert.deepEqual((await u.push(all(1000))).failed, []);
    assert.equal(await stored(u), generic.length + 6);

    // One set first, then everything. The app sends deletions without the record.
    await u.push([rec('workout_set', 's1', 1500, { workoutId: 'w' }, 'delete')]);
    assert.deepEqual((await store.c.workout_sets.findMany({ userId: u.id })).map((s) => s.id), ['s2']);
    const deletions = all(2000).filter((r) => r.entityType !== 'daily_activity').map((r) => ({ ...r, operation: 'delete', payload: {} }));
    for (const attempt of ['first', 'repeated because the reply was lost']) {
      const res = await u.push(deletions);
      assert.equal(res.ackedIds.length, deletions.length, attempt);
      assert.equal(await stored(u), 0, attempt);
      const kept = await copies();
      assert.equal(Object.keys(kept).length, generic.length + 6);
      assert.equal(kept['activity::x'].payload.name, 'my activity');
      assert.deepEqual([kept['exercise::ex'].name, kept['exercise::ex'].equipment], ['My Curl', 'cable']);
      assert.deepEqual([kept['food_entry::f'].foodName, kept['food_entry::f'].caloriesKcal], ['Rice', 200]);
      assert.deepEqual([kept['workout::w'].name, kept['workout_set::s1'].reps, kept['workout_set::s2'].reps], ['Push', 5, 5]);
      assert.equal(kept['body_measurement::m'].bodyWeightGrams, 80_000);
    }
    const [summary] = await store.c.daily_activities.findMany({ userId: u.id });
    assert.deepEqual([summary.bodyWeightGrams, summary.notes, summary.workoutCount, summary.caloriesConsumed], [null, '', 0, 0], "the day's summary forgets them too");

    // Other phones are told, without the copies.
    const snap = await u.pull();
    assert.equal(snap.tombstones.length, generic.length + 6);
    assert.ok(snap.tombstones.every((t) => t.deletedAtMs && !('snapshot' in t)));
    assert.deepEqual((await u.inventory()).items, {});

    // An older copy on another phone stays out, a set of the deleted workout too; undoing works.
    await u.push([...all(1800), rec('workout_set', 's1', 1400, { workoutId: 'w' }), rec('workout_set', 's9', 1800, { workoutId: 'w' })]);
    await u.push(deletions.map((r) => ({ ...r, updatedAtMs: 1200 })));
    await u.push(all(1900));
    assert.equal(await stored(u), 0);
    await u.push(all(3000));
    assert.equal(await stored(u), generic.length + 6);
    assert.equal(await stored(other), generic.length + 6, 'the other account is untouched');
  });

  it('records an earlier version only flagged as deleted are removed at the start', async ({ newUser, store }) => {
    const u = await newUser();
    await u.push([rec('activity', 'live', 1000, { name: 'Run' }), rec('activity', 'gone', 1000, { name: 'Swim' })]);
    const id = 'activity::gone';
    await store.c.user_records.upsertOne({ userId: u.id, id }, { ...(await store.c.user_records.findOne({ userId: u.id, id })), deleted: true, updatedAtMs: 2000 });
    assert.equal(await store.removeDeletedRecords(), 1);
    assert.deepEqual((await store.c.user_records.findMany({ userId: u.id })).map((r) => r.entityId), ['live']);
    const [t] = await store.c.deleted_tombstones.findMany({ userId: u.id });
    assert.deepEqual([t.id, t.deletedAtMs, t.snapshot.payload.name], [id, 2000, 'Swim']);
    assert.equal(await store.removeDeletedRecords(), 0);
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
