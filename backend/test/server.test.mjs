import test from 'node:test';
import assert from 'node:assert/strict';
import { createNutritionBackendServer } from '../src/server.mjs';
import { photoItem } from '../src/photo_items.mjs';
import { analyzeFoodPhotoWithGemini } from '../src/vision_analyzer.mjs';

async function startTestServer(options = {}) {
  const server = createNutritionBackendServer(options);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  return {
    server,
    baseUrl: `http://127.0.0.1:${addr.port}`,
  };
}

test('GET /health returns status without exposing secrets', async () => {
  const prevGemini = process.env.GEMINI_API_KEY;
  process.env.GEMINI_API_KEY = 'super_secret_do_not_leak';
  const { server, baseUrl } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.status, 200);
    const bodyText = await res.text();
    assert.equal(bodyText.includes('super_secret_do_not_leak'), false);
    const json = JSON.parse(bodyText);
    assert.equal(json.status, 'ok');
    assert.equal(json.visionConfigured, true);
  } finally {
    process.env.GEMINI_API_KEY = prevGemini;
    server.close();
  }
});

test('POST /api/v1/nutrition/analyze-image deduplicates identical requests by requestId', async () => {
  let callCount = 0;
  const mockAnalyze = async ({ requestId }) => {
    callCount++;
    return {
      requestId,
      provider: 'mock-gemini',
      analyzedAtMs: Date.now(),
      estimateDisclaimer: 'AI estimates only.',
      uncertaintyNotes: ['Ghee amount cannot be measured from the image.'],
      items: [
        photoItem({
          name: 'Plain Idli',
          quantity: 3,
          unit: 'piece',
          estimatedGrams: 135,
          caloriesKcal: 197,
          proteinGrams: 6.1,
          carbsGrams: 40.8,
          fatGrams: 0.8,
          fiberGrams: 1.9,
          confidence: 'high',
        }),
      ],
    };
  };

  const { server, baseUrl } = await startTestServer({ analyzeFn: mockAnalyze });
  try {
    const sampleBase64 = Buffer.from('fake-jpeg-bytes').toString('base64');
    const payload = {
      requestId: 'req-dedup-1',
      imageBase64: sampleBase64,
      mimeType: 'image/jpeg',
    };

    const [r1, r2] = await Promise.all([
      fetch(`${baseUrl}/api/v1/nutrition/analyze-image`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      }),
      fetch(`${baseUrl}/api/v1/nutrition/analyze-image`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      }),
    ]);

    assert.equal(r1.status, 200);
    assert.equal(r2.status, 200);
    assert.equal(callCount, 1);

    const j1 = await r1.json();
    const j2 = await r2.json();
    assert.equal(j1.requestId, 'req-dedup-1');
    assert.equal(j2.items[0].name, 'Plain Idli');
    assert.ok(j1.estimateDisclaimer.toLowerCase().includes('estimate'));
  } finally {
    server.close();
  }
});

test('POST /api/v1/nutrition/analyze-image rejects invalid mime type & missing image', async () => {
  const { server, baseUrl } = await startTestServer();
  try {
    const missingRes = await fetch(`${baseUrl}/api/v1/nutrition/analyze-image`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ mimeType: 'image/jpeg' }),
    });
    assert.equal(missingRes.status, 400);

    const badMimeRes = await fetch(`${baseUrl}/api/v1/nutrition/analyze-image`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        imageBase64: Buffer.from('123').toString('base64'),
        mimeType: 'application/pdf',
      }),
    });
    assert.equal(badMimeRes.status, 400);
  } finally {
    server.close();
  }
});

test('analyzeFoodPhotoWithGemini normalizes Indian meal items cleanly with mocked upstream', async () => {
  const fakeFetch = async () => ({
    ok: true,
    json: async () => ({
      candidates: [
        {
          content: {
            parts: [
              {
                text: JSON.stringify({
                  items: [
                    {
                      name: 'Whole Wheat Chapati',
                      quantity: 2,
                      unit: 'pieces',
                      estimatedGrams: 70,
                      caloriesKcal: 192,
                      proteinGrams: 6.4,
                      carbsGrams: 37.8,
                      fatGrams: 1.5,
                      fiberGrams: 4.8,
                      confidence: 'high',
                    },
                    {
                      name: 'Toor Dal',
                      quantity: 1,
                      unit: 'bowl',
                      estimatedGrams: 150,
                      caloriesKcal: 168,
                      proteinGrams: 9.9,
                      carbsGrams: 26.1,
                      fatGrams: 2.4,
                      fiberGrams: 6.7,
                      confidence: 'medium',
                      uncertaintyNote: 'Dal thickness and tadka oil are approximate.',
                    },
                  ],
                  uncertaintyNotes: ['Possible unseen ghee brushed on rotis.'],
                }),
              },
            ],
          },
        },
      ],
    }),
  });

  const result = await analyzeFoodPhotoWithGemini({
    imageBase64: Buffer.from('img').toString('base64'),
    mimeType: 'image/jpeg',
    requestId: 'req-indian-1',
    apiKey: 'test-key-server-only',
    fetchImpl: fakeFetch,
  });

  assert.equal(result.items.length, 2);
  assert.equal(result.items[0].unit, 'piece');
  assert.equal(result.items[1].unit, 'katori');
  assert.equal(result.uncertaintyNotes.length, 1);
  assert.match(result.estimateDisclaimer, /estimated/);
});

test('GET / returns service status, CORS matches comma-separated origins, and data URI base64 strips cleanly', async () => {
  let receivedBase64 = '';
  const mockAnalyze = async ({ imageBase64, requestId }) => {
    receivedBase64 = imageBase64;
    return {
      requestId,
      provider: 'mock-gemini',
      analyzedAtMs: Date.now(),
      estimateDisclaimer: 'AI estimates only.',
      uncertaintyNotes: [],
      items: [],
    };
  };
  const { server, baseUrl } = await startTestServer({
    analyzeFn: mockAnalyze,
    allowedOrigins: 'https://first.example, https://second.example',
  });
  try {
    const rootRes = await fetch(`${baseUrl}/`, {
      headers: { Origin: 'https://second.example' },
    });
    assert.equal(rootRes.status, 200);
    assert.equal(rootRes.headers.get('access-control-allow-origin'), 'https://second.example');
    const rootJson = await rootRes.json();
    assert.equal(rootJson.status, 'ok');
    assert.ok(Array.isArray(rootJson.endpoints));

    const dataUriRes = await fetch(`${baseUrl}/api/v1/nutrition/analyze-image`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        imageBase64: `data:image/jpeg;base64,${Buffer.from('abc').toString('base64')}`,
        mimeType: 'image/jpeg',
      }),
    });
    assert.equal(dataUriRes.status, 200);
    assert.equal(receivedBase64, Buffer.from('abc').toString('base64'));
  } finally {
    server.close();
  }
});

test('analyzeFoodPhotoWithGemini handles corrupted JSON braces gracefully without 500 throw', async () => {
  const fakeFetch = async () => ({
    ok: true,
    json: async () => ({
      candidates: [
        {
          content: {
            parts: [{ text: 'Sorry {not: valid json}' }],
          },
        },
      ],
    }),
  });
  const result = await analyzeFoodPhotoWithGemini({
    imageBase64: Buffer.from('img').toString('base64'),
    mimeType: 'image/jpeg',
    requestId: 'req-bad-json',
    apiKey: 'test-key-server-only',
    fetchImpl: fakeFetch,
  });
  assert.deepEqual(result.items, []);
  assert.ok(result.uncertaintyNotes.length >= 1);
});

test('analyzeFoodPhotoWithGemini uses high-res thinking budget and falls back cleanly on unsupported 400', async () => {
  const calls = [];
  const fakeFetch = async (_url, init) => {
    const body = JSON.parse(init.body);
    calls.push(body.generationConfig);
    if (calls.length === 1) {
      return {
        ok: false,
        status: 400,
        text: async () => 'Invalid JSON payload received. Unknown name "thinkingConfig"',
      };
    }
    return {
      ok: true,
      json: async () => ({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: JSON.stringify({
                    items: [
                      {
                        name: 'Cucumber',
                        referenceId: 'food-cucumber',
                        visualBasis: '8 thin slices ~50g',
                        quantity: 50,
                        unit: 'g',
                        estimatedGrams: 50,
                        caloriesKcal: 8,
                        proteinGrams: 0.4,
                        carbsGrams: 1.8,
                        fatGrams: 0.1,
                        confidence: 'high',
                      },
                    ],
                    uncertaintyNotes: [],
                  }),
                },
              ],
            },
          },
        ],
      }),
    };
  };

  const res = await analyzeFoodPhotoWithGemini({
    imageBase64: Buffer.from('img').toString('base64'),
    mimeType: 'image/jpeg',
    requestId: 'req-fallback-1',
    apiKey: 'test-key-server-only',
    model: 'gemini-2.5-flash',
    fetchImpl: fakeFetch,
  });

  assert.equal(calls.length, 2);
  assert.equal(calls[0].thinkingConfig.thinkingBudget, 2048);
  assert.equal(calls[0].mediaResolution, 'MEDIA_RESOLUTION_HIGH');
  assert.equal(calls[1].thinkingConfig, undefined);
  assert.equal(res.items.length, 1);
  assert.equal(res.items[0].caloriesKcal, 8);
  assert.equal(res.totals.caloriesKcal, 8);
});


test('limits photo analyses and logins per caller, and answers repeated requests from memory', async () => {
  let calls = 0;
  const analyzeFn = async ({ requestId }) => {
    calls++;
    return { requestId, items: [] };
  };
  const { server, baseUrl } = await startTestServer({
    analyzeFn,
    maxAnalysesPerHour: 2,
    adminEmail: 'admin@test.local',
    adminPassword: 'correct-horse',
    adminJwtSecret: 'test-admin-secret-0123456789',
  });
  const post = (path, body, ip) =>
    fetch(`${baseUrl}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'cf-connecting-ip': ip },
      body: JSON.stringify(body),
    });
  const photo = (requestId, ip) =>
    post('/api/v1/nutrition/analyze-image', { requestId, imageBase64: 'AAAA', mimeType: 'image/jpeg' }, ip);
  try {
    assert.equal((await photo('a', '1.1.1.1')).status, 200);
    assert.equal((await photo('b', '1.1.1.1')).status, 200);
    const refused = await photo('c', '1.1.1.1');
    assert.equal(refused.status, 429);
    assert.match((await refused.json()).error, /Try again in \d+ minutes/);
    assert.equal((await photo('b', '1.1.1.1')).status, 200, 'the same photo again costs nothing');
    assert.equal((await photo('c', '2.2.2.2')).status, 200, 'other people are not affected');
    assert.equal(calls, 3);

    const login = (password, ip) => post('/api/v1/admin/login', { email: 'admin@test.local', password }, ip);
    for (let i = 0; i < 10; i++) assert.equal((await login('wrong', '3.3.3.3')).status, 401);
    assert.equal((await login('correct-horse', '3.3.3.3')).status, 429);
  } finally {
    server.close();
  }
});

test('unexpected errors do not reveal internal details', async () => {
  const { server, baseUrl } = await startTestServer({
    searchFn: async () => {
      throw new Error('connect ECONNREFUSED db-host.internal:27017');
    },
  });
  try {
    const res = await fetch(`${baseUrl}/api/v1/nutrition/foods/search?q=rice`);
    assert.equal(res.status, 500);
    const text = await res.text();
    assert.equal(text.includes('db-host'), false);
    assert.equal(JSON.parse(text).code, 'INTERNAL_ERROR');
  } finally {
    server.close();
  }
});

test('an address that cannot be read is the fault of the caller', async () => {
  const { server, baseUrl } = await startTestServer({});
  try {
    const res = await fetch(`${baseUrl}//`);
    assert.equal(res.status, 400);
    assert.equal((await res.json()).code, 'BAD_REQUEST');
  } finally {
    server.close();
  }
});
