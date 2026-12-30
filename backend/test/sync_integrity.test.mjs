import test from 'node:test';
import assert from 'node:assert/strict';
import { createNutritionBackendServer } from '../src/server.mjs';
import { createInMemoryCloudStore } from '../src/cloud_store.mjs';

async function start() {
  const store = createInMemoryCloudStore();
  const server = createNutritionBackendServer({
    cloudStore: store,
    jwtSecret: 'test-user-secret-0123456789abcdef',
    adminJwtSecret: 'test-admin-secret-0123456789abcdef',
    clientAppToken: '',
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = async (method, path, { token, body } = {}) => {
    const res = await fetch(base + path, {
      method,
      headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    });
    return { status: res.status, json: await res.json().catch(() => null) };
  };
  const reg = await call('POST', '/api/v1/auth/register', { body: { email: `u${Date.now()}${Math.random()}@x.io`, password: 'secret123', displayName: 'U' } });
  const token = reg.json.accessToken;
  let n = 0;
  const push = (records) =>
    call('POST', '/api/v1/sync/push', { token, body: { syncBatchId: `b${++n}-${Math.random()}`, records } });
  const pull = () => call('GET', '/api/v1/sync/pull', { token });
  return { server, store, call, push, pull, token, email: reg.json.user.email };
}

const rec = (entityType, entityId, updatedAtMs, payload, operation = 'upsert') => ({
  queueId: `${entityType}::${entityId}`,
  entityType,
  entityId,
  operation,
  updatedAtMs,
  payload,
});

test('a stale queued profile/targets/settings never overwrites newer data', async () => {
  const t = await start();
  try {
    await t.push([
      rec('profile', 'p', 2000, { displayName: 'New', weeklyWorkoutGoal: 5 }),
      rec('nutrition_targets', 'n', 2000, { caloriesKcal: 2500, proteinGrams: 160 }),
      rec('user_settings', 's', 2000, { weightUnit: 'lb', defaultRestSeconds: 120 }),
    ]);
    // A new device whose first pull failed queues its defaults with an older timestamp.
    const r = await t.push([
      rec('profile', 'p', 1000, { displayName: 'Default', weeklyWorkoutGoal: 4 }),
      rec('nutrition_targets', 'n', 1000, { caloriesKcal: 2200, proteinGrams: 140 }),
      rec('user_settings', 's', 1000, { weightUnit: 'kg', defaultRestSeconds: 90 }),
    ]);
    assert.equal(r.json.ackedIds.length, 3, 'stale records are acknowledged (not retried forever)');
    const snap = (await t.pull()).json;
    assert.equal(snap.profile.displayName, 'New');
    assert.equal(snap.profile.weeklyWorkoutGoal, 5);
    assert.equal(snap.nutritionTargets.caloriesKcal, 2500);
    assert.equal(snap.settings.weightUnit, 'lb');
    assert.equal(snap.settings.defaultRestSeconds, 120);
  } finally {
    t.server.close();
  }
});

test('all user settings are stored and restored (not just 8 of them)', async () => {
  const t = await start();
  try {
    const settings = {
      themeMode: 'dark', weightUnit: 'kg', distanceUnit: 'km', defaultRestSeconds: 75, betweenExercisesRestSeconds: 150,
      timerSoundKey: 'chime', keepScreenAwake: true, previousValueMode: 'same_set', vibrationPattern: 'pulse',
      restTimerMode: 'auto', activeSplitId: 'split-1', prSoundKey: 'victory', showRpe: true, weekStartDay: 7,
    };
    await t.push([rec('user_settings', 's', 5000, settings)]);
    const got = (await t.pull()).json.settings;
    for (const [k, v] of Object.entries(settings)) assert.deepEqual(got[k], v, `setting ${k}`);
  } finally {
    t.server.close();
  }
});

test('null clears a field and 0 is kept, instead of being ignored or coerced', async () => {
  const t = await start();
  try {
    await t.push([rec('body_measurement', 'm1', 1000, { measuredAtMs: 1000, bodyWeightGrams: 80000, waistMm: 900 })]);
    await t.push([rec('body_measurement', 'm1', 2000, { measuredAtMs: 1000, bodyWeightGrams: 79000, waistMm: null })]);
    await t.push([rec('nutrition_targets', 'n', 3000, { caloriesKcal: 2000, fiberGrams: 0 })]);
    await t.push([rec('food_entry', 'f1', 1000, { loggedDateKey: '2026-12-19', loggedAtMs: 1000, foodName: 'water', quantity: 0, caloriesKcal: 0 })]);
    const snap = (await t.pull()).json;
    const m = snap.bodyMeasurements.find((x) => x.id === 'm1');
    assert.equal(m.bodyWeightGrams, 79000);
    assert.equal(m.waistMm, null, 'cleared on the phone -> cleared on the server');
    assert.equal(snap.nutritionTargets.fiberGrams, 0, 'a 0 target is not replaced by the default');
    assert.equal(snap.foodEntries.find((x) => x.id === 'f1').quantity, 0);
  } finally {
    t.server.close();
  }
});

test('a deleted workout is not resurrected by a stale device', async () => {
  const t = await start();
  try {
    const w = { name: 'Push', status: 'completed', startedAtMs: 1000, localDateKey: '2026-12-19', exercises: [] };
    await t.push([rec('workout', 'w1', 1000, w)]);
    await t.push([rec('workout', 'w1', 3000, {}, 'delete')]);
    await t.push([rec('workout', 'w1', 2000, w)]); // older edit from another device
    const snap = (await t.pull()).json;
    assert.equal(snap.workouts.find((x) => x.id === 'w1'), undefined);
  } finally {
    t.server.close();
  }
});

test('one bad record is reported without blocking the rest of the batch', async () => {
  const t = await start();
  try {
    const r = await t.push([
      rec('food_entry', 'ok1', 1000, { loggedDateKey: '2026-12-19', loggedAtMs: 1000, foodName: 'rice', caloriesKcal: 200 }),
      rec('workout', 'bad', 1000, { name: 'Bad', status: 'completed', startedAtMs: 1000, exercises: [null] }),
      rec('food_entry', 'ok2', 1000, { loggedDateKey: '2026-12-19', loggedAtMs: 1000, foodName: 'dal', caloriesKcal: 150 }),
    ]);
    assert.equal(r.status, 200);
    assert.deepEqual(r.json.ackedIds.sort(), ['food_entry::ok1', 'food_entry::ok2']);
    assert.equal(r.json.failed.length, 1);
    assert.equal(r.json.failed[0].entityId, 'bad');
  } finally {
    t.server.close();
  }
});

test('sync never rewrites auth fields on the user document', async () => {
  const t = await start();
  try {
    const before = await t.store.findUserByEmail(t.email);
    await t.push([rec('profile', 'p', 1000, { displayName: 'X' })]);
    const after = await t.store.findUserByEmail(t.email);
    assert.equal(after.passwordHash, before.passwordHash);
    assert.equal(after.sessionVersion, before.sessionVersion);
    const login = await t.call('POST', '/api/v1/auth/login', { body: { email: t.email, password: 'secret123' } });
    assert.equal(login.status, 200);
  } finally {
    t.server.close();
  }
});

test('MYVERSE ID tokens sign in to the linked IronLog account only (additive SSO)', async () => {
  const crypto = await import('node:crypto');
  const { publicKey, privateKey } = crypto.generateKeyPairSync('ed25519');
  const pem = publicKey.export({ type: 'spki', format: 'pem' }).toString();
  const store = createInMemoryCloudStore();
  const server = createNutritionBackendServer({
    cloudStore: store, jwtSecret: 'test-user-secret-0123456789abcdef', adminJwtSecret: 'test-admin-secret-0123456789abcdef',
    clientAppToken: '', myverseIdPublicKey: pem,
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const post = (p, body, token) => fetch(base + p, { method: 'POST', headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify(body) });
  try {
    const a = await (await post('/api/v1/auth/register', { email: 'a@x.io', password: 'secret123' })).json();
    const b = await (await post('/api/v1/auth/register', { email: 'b@x.io', password: 'secret123' })).json();
    await post('/api/v1/sync/push', { syncBatchId: 'x', records: [{ queueId: 'f', entityType: 'food_entry', entityId: 'f1', operation: 'upsert', updatedAtMs: 1, payload: { loggedDateKey: '2026-12-19', loggedAtMs: 1, foodName: 'A only', caloriesKcal: 1 } }] }, a.accessToken);
    const sign = (claims) => {
      const enc = (v) => Buffer.from(JSON.stringify(v)).toString('base64url');
      const u = `${enc({ alg: 'EdDSA', typ: 'JWT' })}.${enc({ iss: 'myverse-id', aud: ['myverse', 'ironlog'], exp: Math.floor(Date.now() / 1000) + 600, sub: 'mv-1', ...claims })}`;
      return `${u}.${crypto.sign(null, Buffer.from(u), privateKey).toString('base64url')}`;
    };
    const pull = (t) => fetch(`${base}/api/v1/sync/pull`, { headers: { Authorization: `Bearer ${t}` } });
    const asA = await pull(sign({ links: { ironlog: a.user.userId } }));
    assert.equal(asA.status, 200);
    assert.equal((await asA.json()).foodEntries[0].foodName, 'A only');
    const asB = await (await pull(sign({ links: { ironlog: b.user.userId } }))).json();
    assert.equal(asB.foodEntries.length, 0, 'a link only ever reaches its own account');
    assert.equal((await pull(sign({ links: {} }))).status, 401, 'unlinked MYVERSE ID is not an IronLog user');
    assert.equal((await pull(sign({ aud: ['myverse'], links: { ironlog: a.user.userId } }))).status, 401, 'audience must include ironlog');
    const forged = sign({ links: { ironlog: a.user.userId } }).slice(0, -3) + 'AAA';
    assert.equal((await pull(forged)).status, 401);
    assert.equal((await pull(a.accessToken)).status, 200, 'IronLog\'s own tokens still work');
  } finally {
    server.close();
  }
});

const workout = (id, at, sets = 20) =>
  rec('workout', id, at, {
    name: id,
    status: 'completed',
    startedAtMs: at,
    exercises: [{ id: `${id}-e`, exerciseId: 'x', exerciseName: 'Bench Press', sets: Array.from({ length: sets }, (_, i) => ({ id: `${id}-s${i}`, weightGrams: 50000, reps: 5, isCompleted: true })) }],
  });

test('the number of database calls does not grow with the size of a push', async () => {
  const t = await start();
  try {
    let calls = 0;
    for (const col of Object.values(t.store.c)) {
      for (const m of ['findOne', 'findMany', 'patchOne', 'bulkUpsert']) {
        const original = col[m].bind(col);
        col[m] = (...a) => (calls++, original(...a));
      }
    }
    await t.push([workout('w0', 1000)]);
    const forOne = calls;
    calls = 0;
    const r = await t.push(Array.from({ length: 80 }, (_, i) => workout(`w${i + 1}`, 2000 + i)));
    assert.equal(r.json.ackedIds.length, 80);
    assert.equal(calls, forOne, 'one workout or eighty: the same number of calls');
    assert.equal((await t.pull()).json.workouts.length, 81);
  } finally {
    t.server.close();
  }
});

test('achievements are kept as sent, returned, listed and deletable', async () => {
  const t = await start();
  try {
    const badge = { id: 'first_workout', title: 'First Workout', earned_at_ms: 1000 };
    const r = await t.push([
      rec('achievement', 'first_workout', 1000, { ...badge, mappedUserId: 'me' }),
      rec('achievement', 'streak_3', 1000, { id: 'streak_3' }),
      rec('food_entry', 'f', 1000, { loggedDateKey: '2026-12-27' }),
    ]);
    assert.deepEqual(r.json.failed, []);
    assert.equal(r.json.ackedIds.length, 3);
    const inventory = () => t.call('GET', '/api/v1/sync/inventory', { token: t.token });
    assert.equal((await inventory()).json.items['achievement::first_workout'], 1000);
    const sent = (await t.pull()).json.records.find((x) => x.entityId === 'first_workout');
    assert.equal(sent.entityType, 'achievement');
    assert.deepEqual(sent.payload, badge);

    await t.push([rec('achievement', 'streak_3', 2000, {}, 'delete')]);
    assert.equal((await inventory()).json.items['achievement::streak_3'], undefined);
    assert.ok((await t.pull()).json.tombstones.some((x) => x.entityType === 'achievement' && x.entityId === 'streak_3'));
  } finally {
    t.server.close();
  }
});

test('achievements are accepted under the names an app may use, other unknown types are not', async () => {
  const t = await start();
  try {
    const accepted = ['achievement', 'achievements', 'user_achievement', 'achievement_unlock', 'earned_achievements'];
    const refused = ['Achievement', 'achievement::x', '$achievement', 'hologram'];
    const r = await t.push([...accepted, ...refused].map((type) => rec(type, '1', 1000, {})));
    assert.deepEqual(r.json.ackedIds, accepted.map((type) => `${type}::1`));
    assert.deepEqual(r.json.failed.map((f) => f.entityType), refused);
    assert.match(r.json.failed[0].error, /not supported by this server/);
  } finally {
    t.server.close();
  }
});

test('a record whose data could not be stored is reported, never acknowledged', async () => {
  const t = await start();
  try {
    const sets = t.store.c.workout_sets;
    const upsert = sets.upsertOne.bind(sets);
    sets.upsertOne = async (f, d) => {
      if (f.id === 'bad-s3') throw new Error('disk full');
      return upsert(f, d);
    };
    const r = await t.push([workout('good', 1000), workout('bad', 1001), rec('food_entry', 'f', 1002, { loggedDateKey: '2026-12-01' })]);
    assert.deepEqual(r.json.ackedIds, ['workout::good', 'food_entry::f']);
    assert.equal(r.json.failed[0].queueId, 'workout::bad');
    sets.upsertOne = upsert;
    assert.deepEqual((await t.push([workout('bad', 1001)])).json.ackedIds, ['workout::bad']);
  } finally {
    t.server.close();
  }
});

test('a lost database connection acknowledges nothing', async () => {
  const t = await start();
  try {
    const foods = t.store.c.food_entries;
    const bulk = foods.bulkUpsert.bind(foods);
    foods.bulkUpsert = async () => {
      throw new Error('connection closed');
    };
    const r = await t.push([rec('food_entry', 'f', 1000, { loggedDateKey: '2026-12-01', caloriesKcal: 100 })]);
    assert.equal(r.status, 500);
    foods.bulkUpsert = bulk;
    assert.equal((await t.push([rec('food_entry', 'f', 1000, { loggedDateKey: '2026-12-01', caloriesKcal: 100 })])).json.ackedIds.length, 1);
    assert.equal((await t.pull()).json.foodEntries.length, 1);
  } finally {
    t.server.close();
  }
});

test('two pushes at the same moment both count in the daily summary', async () => {
  const t = await start();
  try {
    await Promise.all(['a', 'b', 'c'].map((id) => t.push([rec('food_entry', id, 1000, { loggedDateKey: '2026-12-01', caloriesKcal: 100 })])));
    const [day] = await t.store.c.nutrition_summaries.findMany({ dateKey: '2026-12-01' });
    assert.equal(day.totalCaloriesKcal, 300);
  } finally {
    t.server.close();
  }
});
