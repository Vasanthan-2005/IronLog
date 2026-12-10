import assert from 'node:assert/strict';
import test from 'node:test';
import { createNutritionBackendServer } from '../src/server.mjs';
import { createInMemoryCloudStore, createResilientCloudStore } from '../src/cloud_store.mjs';
import { hashPassword } from '../src/security.mjs';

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
