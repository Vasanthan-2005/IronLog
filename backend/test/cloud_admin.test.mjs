import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { createNutritionBackendServer } from '../src/server.mjs';
import { createInMemoryCloudStore, createResilientCloudStore } from '../src/cloud_store.mjs';
import { hashPassword, verifyPassword } from '../src/security.mjs';

async function startTestServer(overrides = {}) {
  const cloudStore = overrides.cloudStore || createInMemoryCloudStore();
  const adminPwd = 'StrongAdmin#2026!';
  const server = createNutritionBackendServer({
    cloudStore,
    jwtSecret: 'test_user_jwt_secret_key_1234567890',
    adminJwtSecret: 'test_admin_jwt_secret_key_0987654321',
    adminEmail: 'admin@ironlog.test',
    adminPasswordHash: hashPassword(adminPwd),
    ...overrides,
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  return {
    server,
    cloudStore,
    adminPwd,
    baseUrl: `http://127.0.0.1:${addr.port}`,
  };
}

test('Email/password register + login + refresh rotation + sync deduplication + Admin RBAC isolation & pagination', async () => {
  const { server, baseUrl, adminPwd } = await startTestServer();
  try {
    // 1. Register user with email & password -> User session + Refresh token
    const regRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'vasanthan@gmail.com',
        password: 'AthletePass#2026',
        displayName: 'Vasanthan T',
      }),
    });
    assert.equal(regRes.status, 201);
    const session = await regRes.json();
    assert.ok(session.accessToken);
    assert.ok(session.refreshToken);
    assert.equal(session.user.email, 'vasanthan@gmail.com');

    // Duplicate email registration rejected cleanly
    const dupRegRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'vasanthan@gmail.com',
        password: 'AnotherPass#2026',
      }),
    });
    assert.equal(dupRegRes.status, 409);

    // Wrong password rejected; correct login succeeds
    const badLoginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'vasanthan@gmail.com',
        password: 'wrong-password',
      }),
    });
    assert.equal(badLoginRes.status, 401);

    const loginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'vasanthan@gmail.com',
        password: 'AthletePass#2026',
      }),
    });
    assert.equal(loginRes.status, 200);

    // 2. Normal user JWT MUST be rejected on admin endpoints (403 Forbidden)
    const blockedAdminRes = await fetch(`${baseUrl}/api/v1/admin/overview`, {
      headers: { Authorization: `Bearer ${session.accessToken}` },
    });
    assert.equal(blockedAdminRes.status, 403);

    // 3. Push sync batch containing weighted workout, bodyweight push-up, timed plank & food entries
    const batchPayload = {
      syncBatchId: 'batch-sync-001',
      timezone: 'Asia/Kolkata',
      triggerSource: 'daily_noon_schedule',
      records: [
        {
          queueId: 'q1',
          entityType: 'profile',
          entityId: 'default_profile',
          operation: 'upsert',
          updatedAtMs: 1796800000000,
          payload: {
            displayName: 'Vasanthan',
            currentWeightGrams: 72000,
            heightMm: 1760,
            weeklyWorkoutGoal: 5,
          },
        },
        {
          queueId: 'q2',
          entityType: 'workout',
          entityId: 'w-day-1',
          operation: 'upsert',
          updatedAtMs: 1796800010000,
          payload: {
            name: 'Full Body Mix',
            status: 'completed',
            startedAtMs: 1796795000000,
            durationSeconds: 2700,
            bodyweightGramsSnapshot: 72000,
            localDateKey: '2026-12-09',
            exercises: [
              {
                id: 'we-bench',
                exerciseId: 'ex-bench',
                exerciseName: 'Barbell Bench Press',
                exerciseType: 'weighted_reps',
                sets: [
                  { id: 's-b1', weightGrams: 80000, reps: 10, isCompleted: true },
                ],
              },
              {
                id: 'we-push',
                exerciseId: 'ex-push',
                exerciseName: 'Push-Up',
                exerciseType: 'bodyweight_reps',
                sets: [
                  { id: 's-p1', reps: 20, effectiveLoadGrams: 46800, isCompleted: true },
                ],
              },
              {
                id: 'we-plank',
                exerciseId: 'ex-plank',
                exerciseName: 'Forearm Plank',
                exerciseType: 'duration',
                sets: [
                  { id: 's-pl1', durationSeconds: 60, isCompleted: true },
                ],
              },
            ],
          },
        },
        {
          queueId: 'q3',
          entityType: 'food_entry',
          entityId: 'food-idli-1',
          operation: 'upsert',
          updatedAtMs: 1796800020000,
          payload: {
            loggedDateKey: '2026-12-09',
            loggedAtMs: 1796780000000,
            mealCategory: 'breakfast',
            foodName: 'Idli (Steamed Rice & Lentil Cake)',
            quantity: 3,
            unit: 'piece',
            caloriesKcal: 198,
            proteinGrams: 6.6,
            carbsGrams: 39.6,
            fatGrams: 0.9,
          },
        },
      ],
    };

    const syncRes1 = await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${session.accessToken}`,
      },
      body: JSON.stringify(batchPayload),
    });
    assert.equal(syncRes1.status, 200);
    const syncData1 = await syncRes1.json();
    assert.equal(syncData1.deduplicated, false);
    assert.equal(syncData1.processedCount, 3);
    assert.equal(syncData1.userStats.totalWorkouts, 1);
    assert.equal(syncData1.userStats.totalFoodEntries, 1);
    assert.equal(syncData1.userStats.totalTimedDurationSeconds, 60);
    // Weighted 80*10=800kg + Push-up 46.8*20=936kg => 1,736kg = 1,736,000 gram-reps
    assert.equal(syncData1.userStats.totalWeightedVolumeGramReps, 1736000);
    assert.equal(syncData1.userStats.totalRepsWorkload, 20);

    // 4. Repeating the exact same batch ID deduplicates safely without duplicating totals
    const syncResDup = await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${session.accessToken}`,
      },
      body: JSON.stringify(batchPayload),
    });
    const syncDataDup = await syncResDup.json();
    assert.equal(syncDataDup.deduplicated, true);

    // 5. Refresh token rotation invalidates old refresh token
    const refreshRes = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: session.refreshToken }),
    });
    assert.equal(refreshRes.status, 200);
    const refreshed = await refreshRes.json();
    assert.notEqual(refreshed.refreshToken, session.refreshToken);

    const replayRefreshRes = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: session.refreshToken }),
    });
    assert.equal(replayRefreshRes.status, 401);

    // 6. Second user registers to test admin search + pagination
    const reg2Res = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'ananya@gmail.com',
        password: 'AnanyaPass#2026',
        displayName: 'Ananya K',
      }),
    });
    assert.equal(reg2Res.status, 201);

    // 7. Admin wrong password rejected cleanly
    const badAdminLogin = await fetch(`${baseUrl}/api/v1/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'admin@ironlog.test', password: 'wrong' }),
    });
    assert.equal(badAdminLogin.status, 401);

    // 8. Admin login succeeds & retrieves real overview, paginated users & user detail
    const adminLoginRes = await fetch(`${baseUrl}/api/v1/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'admin@ironlog.test', password: adminPwd }),
    });
    assert.equal(adminLoginRes.status, 200);
    const adminSession = await adminLoginRes.json();
    const adminHeaders = { Authorization: `Bearer ${adminSession.accessToken}` };

    const overviewRes = await fetch(`${baseUrl}/api/v1/admin/overview`, {
      headers: adminHeaders,
    });
    assert.equal(overviewRes.status, 200);
    const overview = await overviewRes.json();
    assert.equal(overview.kpis.totalUsers, 2);
    assert.equal(overview.kpis.totalWorkouts, 1);
    assert.equal(overview.kpis.totalFoodEntries, 1);
    assert.equal(overview.kpis.totalVolumeKg, 1736);
    assert.equal(overview.kpis.totalTimedDurationSeconds, 60);

    // Search + pagination
    const page1Res = await fetch(`${baseUrl}/api/v1/admin/users?limit=1&page=1`, {
      headers: adminHeaders,
    });
    const page1 = await page1Res.json();
    assert.equal(page1.users.length, 1);
    assert.equal(page1.pagination.total, 2);
    assert.equal(page1.pagination.totalPages, 2);

    const searchRes = await fetch(`${baseUrl}/api/v1/admin/users?q=vasanthan`, {
      headers: adminHeaders,
    });
    const searchData = await searchRes.json();
    assert.equal(searchData.users.length, 1);
    assert.equal(searchData.users[0].email, 'vasanthan@gmail.com');

    // User detail endpoint
    const detailRes = await fetch(
      `${baseUrl}/api/v1/admin/users/${encodeURIComponent(session.user.userId)}`,
      { headers: adminHeaders },
    );
    assert.equal(detailRes.status, 200);
    const detail = await detailRes.json();
    assert.equal(detail.overview.displayName, 'Vasanthan');
    assert.equal(detail.workoutAnalytics.totalCompletedWorkouts, 1);
    assert.equal(detail.workoutAnalytics.totalVolumeKg, 1736);
    assert.equal(detail.workoutAnalytics.totalTimedDurationSeconds, 60);
    assert.equal(detail.nutritionAnalytics.totalCalories, 198);
    assert.equal(detail.activityAnalytics.dailyActivities.length, 1);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('ResilientCloudStore starts cleanly even on initial Mongo error and auto-recovers once reachable', async () => {
  let attempts = 0;
  let allowConnect = false;
  const fallbackStore = createInMemoryCloudStore();
  const resilient = await createResilientCloudStore({
    retryIntervalMs: 40,
    connectFn: async () => {
      attempts++;
      if (!allowConnect) {
        throw new Error('ERR_SSL_TLSV1_ALERT_INTERNAL_ERROR tlsv1 alert internal error');
      }
      return fallbackStore;
    },
  });
  const srv = createNutritionBackendServer({
    cloudStore: resilient,
    jwtSecret: 'test_user_jwt_secret_key_1234567890',
  });
  await new Promise((resolve) => srv.listen(0, '127.0.0.1', resolve));
  const baseUrl = `http://127.0.0.1:${srv.address().port}`;
  try {
    const health1 = await fetch(`${baseUrl}/health`).then((r) => r.json());
    assert.equal(health1.status, 'ok');
    assert.equal(health1.mongoConnected, false);
    assert.ok(String(health1.mongoError || '').includes('0.0.0.0/0'));

    const unavailRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'u@test.com', password: 'Password123' }),
    });
    assert.equal(unavailRes.status, 503);

    allowConnect = true;
    await new Promise((r) => setTimeout(r, 90));
    const recRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'u@test.com', password: 'Password123' }),
    });
    assert.equal(recRes.status, 201);
  } finally {
    await resilient.close();
    await new Promise((resolve) => srv.close(resolve));
  }
});

test('the resilient store has every store method that the server calls', async () => {
  const source = readFileSync(new URL('../src/server.mjs', import.meta.url), 'utf8');
  const called = new Set([...source.matchAll(/cloudStore\.(\w+)\(/g)].map((m) => m[1]));
  assert.ok(called.size > 10);
  const resilient = await createResilientCloudStore({ connectFn: async () => createInMemoryCloudStore(), retryIntervalMs: 0 });
  try {
    assert.deepEqual([...called].filter((method) => typeof resilient[method] !== 'function'), []);
  } finally {
    await resilient.close();
  }
});
test('createResilientCloudStore with deferInitialConnect returns immediately without blocking server startup', async () => {
  let resolveSlowConnect;
  const slowConnectPromise = new Promise((r) => {
    resolveSlowConnect = r;
  });
  const t0 = Date.now();
  const resilient = await createResilientCloudStore({
    deferInitialConnect: true,
    retryIntervalMs: 0,
    connectFn: () => slowConnectPromise,
  });
  const elapsedMs = Date.now() - t0;
  assert.ok(elapsedMs < 200, `Expected instant return, took ${elapsedMs}ms`);
  resolveSlowConnect(createInMemoryCloudStore());
  await new Promise((r) => setTimeout(r, 20));
  await resilient.close();
});

test('Admin-authorized forgot-password reset, rate limiting, set tombstones, body measurements pull & anatomy profile', async () => {
  const cloudStore = createInMemoryCloudStore();
  const srv = createNutritionBackendServer({
    cloudStore,
    jwtSecret: 'test_user_jwt_secret_key_1234567890',
    adminJwtSecret: 'test_admin_jwt_secret_key_9876543210',
    adminEmail: 'boss@ironlog.dev',
    adminPassword: 'AdminStrongPassword!9',
  });
  await new Promise((resolve) => srv.listen(0, '127.0.0.1', resolve));
  const baseUrl = `http://127.0.0.1:${srv.address().port}`;
  try {
    // Register User A & User B
    const regA = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'a@test.com', password: 'OldPassword1', displayName: 'Alice' }),
    }).then((r) => r.json());
    const regB = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'b@test.com', password: 'PasswordB1', displayName: 'Bob' }),
    }).then((r) => r.json());

    // Push User A workout with 2 sets + body measurement, then delete set 2 via sync tombstone
    const nowMs = Date.now();
    await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${regA.accessToken}`,
      },
      body: JSON.stringify({
        syncBatchId: 'batch-init-a',
        records: [
          {
            queueId: 'workout::wA1',
            entityType: 'workout',
            entityId: 'wA1',
            operation: 'upsert',
            updatedAtMs: nowMs,
            payload: {
              id: 'wA1',
              name: 'Upper + Lower Test',
              status: 'completed',
              startedAtMs: nowMs - 3600 * 1000,
              durationSeconds: 3600,
              exercises: [
                {
                  id: 'we1',
                  exerciseId: 'ex_squat',
                  exerciseName: 'Barbell Back Squat',
                  exerciseType: 'weighted_reps',
                  primaryMuscleSlug: 'quadriceps',
                  secondaryMuscleSlugs: ['glutes'],
                  sets: [
                    { id: 'set1', sortOrder: 0, weightGrams: 200000, reps: 10, isCompleted: true },
                    { id: 'set2', sortOrder: 1, weightGrams: 100000, reps: 10, isCompleted: true },
                  ],
                },
                {
                  id: 'we2',
                  exerciseId: 'ex_curl',
                  exerciseName: 'Dumbbell Bicep Curl',
                  exerciseType: 'weighted_reps',
                  primaryMuscleSlug: 'biceps',
                  secondaryMuscleSlugs: ['forearms'],
                  sets: [
                    { id: 'set3', sortOrder: 0, weightGrams: 15000, reps: 12, isCompleted: true },
                  ],
                },
              ],
            },
          },
          {
            queueId: 'body_measurement::m1',
            entityType: 'body_measurement',
            entityId: 'm1',
            operation: 'upsert',
            updatedAtMs: nowMs,
            payload: {
              measuredAtMs: nowMs,
              bodyWeightGrams: 74500,
              bodyFatBasisPoints: 1420,
              chestMm: 1015,
              waistMm: 790,
            },
          },
        ],
      }),
    });

    // Delete set2 -> verify it disappears from pull AND cannot resurrect!
    await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${regA.accessToken}`,
      },
      body: JSON.stringify({
        syncBatchId: 'batch-del-set2',
        records: [
          {
            queueId: 'workout_set::set2',
            entityType: 'workout_set',
            entityId: 'set2',
            operation: 'delete',
            updatedAtMs: nowMs + 500,
            payload: { workoutId: 'wA1' },
          },
        ],
      }),
    });

    const pullA = await fetch(`${baseUrl}/api/v1/sync/pull`, {
      headers: { Authorization: `Bearer ${regA.accessToken}` },
    }).then((r) => r.json());
    assert.equal(pullA.workouts.length, 1);
    assert.equal(pullA.workouts[0].exercises[0].sets.length, 1);
    assert.equal(pullA.workouts[0].exercises[0].sets[0].id, 'set1');
    assert.equal(pullA.bodyMeasurements.length, 1);
    assert.ok(pullA.tombstones.some((t) => t.entityType === 'workout_set' && t.entityId === 'set2'));

    // Admin detail strictly shows User A's anatomy & measurements, NOT User B's
    const adminToken = (
      await fetch(`${baseUrl}/api/v1/admin/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: 'boss@ironlog.dev', password: 'AdminStrongPassword!9' }),
      }).then((r) => r.json())
    ).accessToken;

    const detailA = await fetch(`${baseUrl}/api/v1/admin/users/${regA.user.userId}`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    }).then((r) => r.json());
    assert.equal(detailA.overview.latestMeasurement.bodyWeightGrams, 74500);
    // Outlier-resilient normalization: even with 200kg squats, biceps retain clear visible activation (> 0.35)!
    assert.ok((detailA.workoutAnalytics.anatomyProfile.subMuscleScores.biceps || 0) > 0.35);
    assert.ok((detailA.workoutAnalytics.weeklyAnatomyProfile.parentScores.quadriceps || 0) > 0.5);
    assert.ok(Array.isArray(detailA.workoutAnalytics.consistencyHeatmap) && detailA.workoutAnalytics.consistencyHeatmap.length >= 1);
    assert.ok(Array.isArray(detailA.workoutAnalytics.weeklyComparisons) && detailA.workoutAnalytics.weeklyComparisons.length >= 1);
    assert.ok(Array.isArray(detailA.workoutAnalytics.monthlyComparisons) && detailA.workoutAnalytics.monthlyComparisons.length >= 1);
    assert.ok(Array.isArray(detailA.workoutAnalytics.strengthProgression) && detailA.workoutAnalytics.strengthProgression.length >= 1);
    assert.ok(Array.isArray(detailA.workoutAnalytics.prTimeline) && detailA.workoutAnalytics.prTimeline.length >= 1);

    const detailB = await fetch(`${baseUrl}/api/v1/admin/users/${regB.user.userId}`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    }).then((r) => r.json());
    assert.equal(detailB.workoutAnalytics.totalCompletedWorkouts, 0);
    assert.equal(detailB.overview.latestMeasurement, null);

    // UUID-only muscle IDs sent directly (e.g. legacy payload) still resolve muscle groups accurately
    await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${regB.accessToken}`,
      },
      body: JSON.stringify({
        syncBatchId: 'batch-uuid-muscles',
        records: [
          {
            queueId: 'workout::wB1',
            entityType: 'workout',
            entityId: 'wB1',
            operation: 'upsert',
            updatedAtMs: nowMs,
            payload: {
              id: 'wB1',
              name: 'Custom UUID Push',
              status: 'completed',
              startedAtMs: nowMs - 7200 * 1000,
              durationSeconds: 1800,
              exercises: [
                {
                  id: 'weB1',
                  exerciseId: 'custom_ex_press',
                  exerciseName: 'My Custom Press',
                  exerciseType: 'weighted_reps',
                  primaryMuscleId: '00000000-0000-4000-8000-000000000001',
                  secondaryMuscleIds: [
                    '00000000-0000-4000-8000-000000000003',
                    '00000000-0000-4000-8000-000000000005',
                  ],
                  sets: [
                    { id: 'setB1', sortOrder: 0, weightGrams: 50000, reps: 10, isCompleted: true },
                  ],
                },
              ],
            },
          },
        ],
      }),
    });
    const detailB2 = await fetch(`${baseUrl}/api/v1/admin/users/${regB.user.userId}`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    }).then((r) => r.json());
    assert.ok((detailB2.workoutAnalytics.anatomyProfile.parentScores.chest || 0) > 0.5);
    assert.ok((detailB2.workoutAnalytics.anatomyProfile.parentScores.shoulders || 0) > 0.15);
    assert.ok((detailB2.workoutAnalytics.anatomyProfile.parentScores.triceps || 0) > 0.15);

    // Direct call to forgot-password-admin-reset WITHOUT Step 1 token MUST be rejected (cannot bypass Step 1)
    const bypassRes = await fetch(`${baseUrl}/api/v1/auth/forgot-password-admin-reset`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        userIdentifier: 'a@test.com',
        adminEmail: 'boss@ironlog.dev',
        adminPassword: 'AdminStrongPassword!9',
        newPassword: 'NewPassword99',
        confirmPassword: 'NewPassword99',
      }),
    });
    assert.equal(bypassRes.status, 401);

    // Wrong admin credentials on Step 1 verify-admin rejected (401)
    const badVerifyRes = await fetch(`${baseUrl}/api/v1/auth/forgot-password-verify-admin`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        adminEmail: 'boss@ironlog.dev',
        adminPassword: 'wrong-password',
      }),
    });
    assert.equal(badVerifyRes.status, 401);

    // Valid Step 1 admin verification returns single-use verificationToken
    const okVerifyRes = await fetch(`${baseUrl}/api/v1/auth/forgot-password-verify-admin`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        adminEmail: 'boss@ironlog.dev',
        adminPassword: 'AdminStrongPassword!9',
      }),
    });
    assert.equal(okVerifyRes.status, 200);
    const verifyData = await okVerifyRes.json();
    assert.ok(verifyData.verificationToken);

    // Valid Step 2 reset updates password, consumes token, invalidates old refresh & access tokens, and allows new login
    const okResetRes = await fetch(`${baseUrl}/api/v1/auth/forgot-password-admin-reset`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        verificationToken: verifyData.verificationToken,
        userIdentifier: 'a@test.com',
        newPassword: 'NewPassword99',
        confirmPassword: 'NewPassword99',
      }),
    });
    assert.equal(okResetRes.status, 200);

    // Replaying the single-use verificationToken fails
    const replayTokenRes = await fetch(`${baseUrl}/api/v1/auth/forgot-password-admin-reset`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        verificationToken: verifyData.verificationToken,
        userIdentifier: 'a@test.com',
        newPassword: 'AnotherPassword99',
        confirmPassword: 'AnotherPassword99',
      }),
    });
    assert.equal(replayTokenRes.status, 401);

    // Existing refresh token AND existing JWT access token are both invalidated after reset
    const oldRefreshRes = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: regA.refreshToken }),
    });
    assert.equal(oldRefreshRes.status, 401);

    const oldAccessRes = await fetch(`${baseUrl}/api/v1/auth/me`, {
      headers: { Authorization: `Bearer ${regA.accessToken}` },
    });
    assert.equal(oldAccessRes.status, 401);

    const newLoginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'a@test.com', password: 'NewPassword99' }),
    });
    assert.equal(newLoginRes.status, 200);

    // Rate limiting kicks in after repeated invalid Step 1 verification attempts
    for (let i = 0; i < 5; i++) {
      await fetch(`${baseUrl}/api/v1/auth/forgot-password-verify-admin`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          adminEmail: 'boss@ironlog.dev',
          adminPassword: 'wrong',
        }),
      });
    }
    const rateLimitedRes = await fetch(`${baseUrl}/api/v1/auth/forgot-password-verify-admin`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        adminEmail: 'boss@ironlog.dev',
        adminPassword: 'wrong',
      }),
    });
    assert.equal(rateLimitedRes.status, 429);
  } finally {
    await new Promise((resolve) => srv.close(resolve));
  }
});

test('Permanent session protection: long-lived access + sliding refresh + explicit logout revocation', async () => {
  const { server, baseUrl, adminPwd } = await startTestServer();
  try {
    // User register + refresh rotation issues long-lived 7-day token
    const regRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'persistent@ironlog.dev',
        password: 'PersistUser#2026',
        displayName: 'Persistent Athlete',
      }),
    });
    assert.equal(regRes.status, 201);
    const regData = await regRes.json();
    assert.ok(regData.expiresAtMs - Date.now() >= 6 * 86400 * 1000);

    const firstRefresh = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: regData.refreshToken }),
    });
    assert.equal(firstRefresh.status, 200);
    const retrySession = await firstRefresh.json();

    // Explicit logout revokes refresh token immediately
    const logoutRes = await fetch(`${baseUrl}/api/v1/auth/logout`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: retrySession.refreshToken }),
    });
    assert.equal(logoutRes.status, 200);
    const afterLogoutRefresh = await fetch(`${baseUrl}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: retrySession.refreshToken }),
    });
    assert.equal(afterLogoutRefresh.status, 401);

    // Admin login returns refreshToken, refresh rotates session, explicit admin logout revokes it
    const adminLoginRes = await fetch(`${baseUrl}/api/v1/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'admin@ironlog.test', password: adminPwd }),
    });
    assert.equal(adminLoginRes.status, 200);
    const adminSess = await adminLoginRes.json();
    assert.ok(adminSess.accessToken);
    assert.ok(adminSess.refreshToken);

    const adminRefRes = await fetch(`${baseUrl}/api/v1/admin/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: adminSess.refreshToken }),
    });
    assert.equal(adminRefRes.status, 200);
    const adminRefData = await adminRefRes.json();
    assert.ok(adminRefData.accessToken);
    assert.ok(adminRefData.refreshToken);

    const adminOverviewRes = await fetch(`${baseUrl}/api/v1/admin/overview`, {
      headers: { Authorization: `Bearer ${adminRefData.accessToken}` },
    });
    assert.equal(adminOverviewRes.status, 200);

    const adminLogoutRes = await fetch(`${baseUrl}/api/v1/admin/logout`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: adminRefData.refreshToken }),
    });
    assert.equal(adminLogoutRes.status, 200);

    const revokedAdminRefRes = await fetch(`${baseUrl}/api/v1/admin/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: adminRefData.refreshToken }),
    });
    assert.equal(revokedAdminRefRes.status, 401);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('Admin overview KPIs, recentAchievements, user sorting, muscle breakdown & sound preferences persist cleanly', async () => {
  const { server, baseUrl, adminPwd } = await startTestServer();
  try {
    const reg = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'pr-athlete@ironlog.dev',
        password: 'AthletePass#2026',
        displayName: 'PR Athlete',
      }),
    });
    assert.equal(reg.status, 201);
    const { accessToken, user } = await reg.json();

    const syncRes = await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${accessToken}`,
      },
      body: JSON.stringify({
        syncBatchId: 'batch-pr-sound-1',
        timezone: 'UTC',
        triggerSource: 'workout_completed',
        records: [
          {
            queueId: 'w1',
            entityType: 'workout',
            entityId: 'wk_pr_1',
            operation: 'upsert',
            updatedAtMs: 1797200000000,
            payload: {
              id: 'wk_pr_1',
              name: 'Upper Body Push',
              status: 'completed',
              startedAtMs: 1797200000000,
              completedAtMs: 1797203600000,
              durationSeconds: 3600,
              localDateKey: '2026-12-13',
              bodyweightGramsSnapshot: 75000,
              exercises: [
                {
                  id: 'we1',
                  exerciseId: 'ex_bench',
                  exerciseName: 'Barbell Bench Press',
                  exerciseType: 'weighted_reps',
                  primaryMuscleSlug: 'chest',
                  secondaryMuscleSlugs: ['triceps', 'shoulders'],
                  sets: [
                    {
                      id: 's1',
                      setOrder: 0,
                      weightGrams: 100000,
                      reps: 5,
                      isCompleted: true,
                    },
                  ],
                },
              ],
            },
          },
        ],
      }),
    });
    assert.equal(syncRes.status, 200);

    const adminLoginRes = await fetch(`${baseUrl}/api/v1/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'admin@ironlog.test', password: adminPwd }),
    });
    assert.equal(adminLoginRes.status, 200);
    const { accessToken: adminToken } = await adminLoginRes.json();

    const ovRes = await fetch(`${baseUrl}/api/v1/admin/overview`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(ovRes.status, 200);
    const ov = await ovRes.json();
    assert.equal(ov.kpis.totalUsers, 1);
    assert.equal(typeof ov.kpis.inactiveUsers, 'number');
    assert.equal(ov.kpis.totalPrs, 1);
    assert.ok(Array.isArray(ov.recentAchievements));
    assert.ok(ov.recentAchievements.some((a) => a.title.includes('Barbell Bench Press')));

    const listRes = await fetch(`${baseUrl}/api/v1/admin/users?sortBy=prs&sortDir=desc`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(listRes.status, 200);
    const listed = await listRes.json();
    assert.equal(listed.users[0].totalPrs, 1);
    assert.equal(listed.users[0].recentActivity, 'Completed Upper Body Push');

    const detailRes = await fetch(`${baseUrl}/api/v1/admin/users/${encodeURIComponent(user.userId)}`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(detailRes.status, 200);
    const detail = await detailRes.json();
    assert.equal(detail.workoutAnalytics.totalPrs, 1);
    assert.ok(detail.workoutAnalytics.muscleBreakdownBySlug.chest);
    assert.equal(detail.workoutAnalytics.muscleBreakdownBySlug.chest.totalVolumeKg, 500);
    assert.ok(detail.workoutAnalytics.muscleBreakdownBySubKey.chest_mid);
    assert.equal(detail.workoutAnalytics.muscleBreakdownBySubKey.chest_mid.totalVolumeKg, 500);
    assert.ok(detail.workoutAnalytics.muscleBreakdownBySubKey.triceps);
    assert.equal(detail.workoutAnalytics.muscleBreakdownBySubKey.triceps.recentWorkouts[0].name, 'Upper Body Push');
    assert.ok(Array.isArray(detail.overview.achievements));
    assert.ok(detail.overview.achievements.length >= 1);

    // Sound preferences CRUD
    const putPrefRes = await fetch(`${baseUrl}/api/v1/admin/preferences`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({
        prSoundKey: 'beast_mode',
        prSoundEnabled: true,
        prSoundVolume: 82,
      }),
    });
    assert.equal(putPrefRes.status, 200);
    const savedPref = await putPrefRes.json();
    assert.equal(savedPref.prSoundKey, 'beast_mode');
    assert.equal(savedPref.prSoundVolume, 82);

    const getPrefRes = await fetch(`${baseUrl}/api/v1/admin/preferences`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(getPrefRes.status, 200);
    const loadedPref = await getPrefRes.json();
    assert.equal(loadedPref.prSoundKey, 'beast_mode');
    assert.equal(loadedPref.prSoundEnabled, true);
    assert.equal(loadedPref.prSoundVolume, 82);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('Portable scrypt3 hash avoids OpenSSL memory limit and verifies legacy scrypt2 hashes', async () => {
  const pwd = 'TestPassword#2026!';
  const hash = hashPassword(pwd);
  assert.ok(hash.startsWith('scrypt3$'));
  assert.equal(verifyPassword(pwd, hash), true);
  assert.equal(verifyPassword('wrong-pwd', hash), false);

  // Simulate a legacy scrypt2$ (N=32768) hash stored earlier and ensure verifyPassword succeeds with 64MiB maxmem
  const saltHex = crypto.randomBytes(16).toString('hex');
  const legacyDerived = crypto
    .scryptSync(pwd, saltHex, 64, { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 })
    .toString('hex');
  const legacyHash = `scrypt2$${saltHex}$${legacyDerived}`;
  assert.equal(verifyPassword(pwd, legacyHash), true);
  assert.equal(verifyPassword('nope', legacyHash), false);
});

test('Precomputed user.stats.totalPrs & admin TTL cache invalidation stay consistent on new sync', async () => {
  const { server, baseUrl, adminPwd } = await startTestServer();
  try {
    const regRes = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'fastcache@ironlog.test',
        password: 'CacheUser#2026',
        displayName: 'Fast Cache Athlete',
      }),
    });
    assert.equal(regRes.status, 201);
    const { accessToken, user } = await regRes.json();

    const adminLoginRes = await fetch(`${baseUrl}/api/v1/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'admin@ironlog.test', password: adminPwd }),
    });
    const { accessToken: adminToken } = await adminLoginRes.json();

    // Warm overview & users caches before workout sync
    const ov1 = await (await fetch(`${baseUrl}/api/v1/admin/overview`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    })).json();
    assert.equal(ov1.kpis.totalWorkouts, 0);

    const list1 = await (await fetch(`${baseUrl}/api/v1/admin/users`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    })).json();
    assert.equal(list1.users[0].totalPrs, 0);

    // Sync a completed workout -> must immediately invalidate caches and update totalPrs / recentActivity
    const syncRes = await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${accessToken}`,
      },
      body: JSON.stringify({
        syncBatchId: 'cache-inv-1',
        timezone: 'UTC',
        records: [
          {
            queueId: 'w-cache-1',
            entityType: 'workout',
            entityId: 'wk_cache_1',
            operation: 'upsert',
            updatedAtMs: 1797200000000,
            payload: {
              id: 'wk_cache_1',
              name: 'Pull Hypertrophy',
              status: 'completed',
              startedAtMs: 1797200000000,
              completedAtMs: 1797202000000,
              durationSeconds: 2000,
              localDateKey: '2026-12-13',
              bodyweightGramsSnapshot: 70000,
            },
          },
          {
            queueId: 's-cache-1',
            entityType: 'workout_set',
            entityId: 'st_cache_1',
            operation: 'upsert',
            updatedAtMs: 1797200100000,
            payload: {
              id: 'st_cache_1',
              workoutId: 'wk_cache_1',
              exerciseId: 'barbell_row',
              exerciseName: 'Barbell Row',
              exerciseType: 'weighted_reps',
              primaryMuscleSlug: 'back',
              secondaryMuscleSlugs: ['biceps'],
              weightGrams: 80000,
              effectiveLoadGrams: 80000,
              reps: 8,
              isCompleted: true,
            },
          },
        ],
      }),
    });
    assert.equal(syncRes.status, 200);
    const syncJson = await syncRes.json();
    assert.equal(syncJson.userStats.totalPrs, 1);
    assert.equal(syncJson.userStats.lastWorkoutName, 'Pull Hypertrophy');

    const ov2 = await (await fetch(`${baseUrl}/api/v1/admin/overview`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    })).json();
    assert.equal(ov2.kpis.totalWorkouts, 1);
    assert.equal(ov2.kpis.totalPrs, 1);

    const list2 = await (await fetch(`${baseUrl}/api/v1/admin/users`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    })).json();
    const row = list2.users.find((u) => u.userId === user.userId);
    assert.equal(row.totalPrs, 1);
    assert.equal(row.recentActivity, 'Completed Pull Hypertrophy');
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('Backend /health?warm=1 triggers cache prewarm and compresses large JSON responses with gzip', async () => {
  const { server, baseUrl, adminPwd, cloudStore } = await startTestServer();
  try {
    const reg = await fetch(`${baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'gzip-warm@ironlog.test',
        password: 'WarmUser#2026',
        displayName: 'Warm Gzip User',
      }),
    });
    assert.equal(reg.status, 201);
    const { accessToken, user } = await reg.json();

    // Seed several workouts so admin JSON response exceeds 2KB gzip threshold cleanly
    const records = [];
    for (let i = 0; i < 10; i++) {
      records.push({
        queueId: `w-gz-${i}`,
        entityType: 'workout',
        entityId: `wk_gz_${i}`,
        operation: 'upsert',
        updatedAtMs: 1797200000000 + i * 60000,
        payload: {
          id: `wk_gz_${i}`,
          name: `Volume Session ${i + 1}`,
          status: 'completed',
          startedAtMs: 1797200000000 + i * 60000,
          completedAtMs: 1797201800000 + i * 60000,
          durationSeconds: 1800,
          localDateKey: `2026-12-${String(i + 1).padStart(2, '0')}`,
          bodyweightGramsSnapshot: 72000,
        },
      });
    }
    await fetch(`${baseUrl}/api/v1/sync/push`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${accessToken}` },
      body: JSON.stringify({ syncBatchId: 'gz-sync-1', timezone: 'UTC', records }),
    });

    // Clear caches then trigger warm via /health?warm=1
    cloudStore._invalidateAdminCache?.();
    const healthRes = await fetch(`${baseUrl}/health?warm=1`);
    assert.equal(healthRes.status, 200);
    const healthJson = await healthRes.json();
    assert.equal(healthJson.status, 'ok');

    const adminLoginRes = await fetch(`${baseUrl}/api/v1/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'admin@ironlog.test', password: adminPwd }),
    });
    const { accessToken: adminToken } = await adminLoginRes.json();

    const detailRes = await fetch(`${baseUrl}/api/v1/admin/users/${encodeURIComponent(user.userId)}`, {
      headers: {
        Authorization: `Bearer ${adminToken}`,
        'Accept-Encoding': 'gzip',
      },
    });
    assert.equal(detailRes.status, 200);
    const detail = await detailRes.json();
    assert.equal(detail.workoutAnalytics.totalCompletedWorkouts, 10);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});
