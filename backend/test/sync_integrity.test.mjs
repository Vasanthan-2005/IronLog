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
