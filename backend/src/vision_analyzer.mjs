import { normalizeAnalyzedItem } from './nutrition_reference.mjs';
import { CATALOG_PROMPT_GUIDE } from './verified_food_densities.mjs';

const SYSTEM_PROMPT = `You are a clinical dietitian and Indian & international spatial food photometrist analyzing a meal photograph.

VERIFIED REFERENCE CATALOG (ID: Name · per 100g/100ml + typical unit weight):
${CATALOG_PROMPT_GUIDE}

SPATIAL PORTION ESTIMATION & PIECE-COUNTING RULES (CRITICAL):
1. COUNT DISCRETE OBJECTS FIRST: Before estimating grams, count every visible piece, slice, wedge, or chunk.
2. NEVER DOUBLE-COUNT HALVED OR CUT PIECES:
   - Two egg yolk halves sitting side-by-side = 1 whole boiled egg (~50g edible), NOT 2 eggs (100g), unless 3-4 halves are clearly present.
   - 3-4 fruit wedges (e.g., white-flesh guava quarters) = ~1 whole small/medium fruit (~80-100g edible), NOT 4 whole fruits.
3. USE METRIC VISUAL ANCHORS IN THE PHOTO:
   - 1 halved boiled egg (~5cm, ~25g per half / 50g whole), standard steel katori (~150ml volume, ~9-10cm diameter), standard dinner plate (~25-27cm diameter), 1 tbsp = 15ml.
   - Typical single-item slice/chunk weights: thin cucumber round ~5-8g, thick carrot coin ~5-8g, raw/sliced okra/bhindi piece ~3-4g, boneless pan-roasted chicken bite ~12-16g, 1 home idli ~45g, 1 thin phulka ~35g, 1 plain dosa ~80g, 1 Malabar parotta ~95g.
4. DO NOT OVER-ESTIMATE BULK RICE OR MEAT:
   - A modest single-layer portion of cooked chicken pieces next to salad on a standard plate is usually 110-160g cooked unless visibly mounded high or filling most of the plate.
   - A standard 150ml Indian katori of cooked white rice holds ~115-125g, NOT 250g.
5. EXCLUDE INEDIBLE REFUSE: Estimate edible weight only (exclude eggshell, fruit peel/rind, mango/sapota seeds, chicken bones).
6. GROUNDING: Set "referenceId" to the closest ID from the Verified Reference Catalog above (or "custom" if not represented) AND report accurate "caloriesPer100", "proteinPer100", "carbsPer100", "fatPer100", "fiberPer100". Put your exact counting & scaling rationale in "visualBasis" (e.g., "2 halves = 1 whole egg (~50g); ~10 medium boneless pan-roasted chicken pieces (~140g)").
7. HONEST UNCERTAINTY: Mention unseen frying oil/ghee, bone fraction, marinade, or hidden stack depth clearly in "uncertaintyNote" and "uncertaintyNotes". If no food is visible, return {"items": [], "uncertaintyNotes": ["No food items could be clearly identified in this photo."]}.`;

const RESPONSE_SCHEMA = {
  type: 'OBJECT',
  properties: {
    items: {
      type: 'ARRAY',
      items: {
        type: 'OBJECT',
        properties: {
          name: { type: 'STRING' },
          referenceId: { type: 'STRING' },
          visualBasis: { type: 'STRING' },
          quantity: { type: 'NUMBER' },
          unit: {
            type: 'STRING',
            enum: ['g', 'ml', 'piece', 'katori', 'cup', 'tbsp', 'tsp', 'slice', 'serving'],
          },
          estimatedGrams: { type: 'NUMBER' },
          caloriesPer100: { type: 'NUMBER' },
          proteinPer100: { type: 'NUMBER' },
          carbsPer100: { type: 'NUMBER' },
          fatPer100: { type: 'NUMBER' },
          fiberPer100: { type: 'NUMBER' },
          caloriesKcal: { type: 'NUMBER' },
          proteinGrams: { type: 'NUMBER' },
          carbsGrams: { type: 'NUMBER' },
          fatGrams: { type: 'NUMBER' },
          fiberGrams: { type: 'NUMBER' },
          confidence: { type: 'STRING', enum: ['high', 'medium', 'low'] },
          uncertaintyNote: { type: 'STRING' },
        },
        required: [
          'name',
          'referenceId',
          'visualBasis',
          'quantity',
          'unit',
          'estimatedGrams',
          'caloriesPer100',
          'proteinPer100',
          'carbsPer100',
          'fatPer100',
          'caloriesKcal',
          'proteinGrams',
          'carbsGrams',
          'fatGrams',
          'confidence',
        ],
      },
    },
    uncertaintyNotes: {
      type: 'ARRAY',
      items: { type: 'STRING' },
    },
  },
  required: ['items', 'uncertaintyNotes'],
};

/**
 * Calls Google Gemini Vision API strictly server-side using process.env.GEMINI_API_KEY.
 */
export async function analyzeFoodPhotoWithGemini({
  imageBase64,
  mimeType,
  mealHint = '',
  contextNote = '',
  requestId = '',
  apiKey = process.env.GEMINI_API_KEY,
  model = process.env.GEMINI_MODEL || 'gemini-2.5-flash',
  fetchImpl = fetch,
}) {
  if (!apiKey || apiKey === 'your_gemini_api_key_here') {
    const err = new Error(
      'Server vision API key is not configured (GEMINI_API_KEY). Configure it on the backend environment.',
    );
    err.code = 'MISSING_API_KEY';
    err.statusCode = 503;
    throw err;
  }

  const promptContext = [
    mealHint ? `Expected meal context: ${mealHint}.` : '',
    contextNote ? `User scale/preparation note: ${contextNote}.` : '',
    'Count every piece/half/slice visible, anchor scale against known objects in the plate, choose referenceId from the catalog where applicable, and return strict JSON.',
  ]
    .filter(Boolean)
    .join(' ');

  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  const supportsAdvancedGen = /gemini-(2\.5|3)/i.test(model);
  const buildPayload = (useAdvanced) => ({
    systemInstruction: {
      parts: [{ text: SYSTEM_PROMPT }],
    },
    contents: [
      {
        role: 'user',
        parts: [
          { text: promptContext },
          {
            inlineData: {
              mimeType,
              data: imageBase64,
            },
          },
        ],
      },
    ],
    generationConfig: {
      temperature: 0.1,
      responseMimeType: 'application/json',
      ...(useAdvanced
        ? {
            responseSchema: RESPONSE_SCHEMA,
            mediaResolution: 'MEDIA_RESOLUTION_HIGH',
            thinkingConfig: {
              thinkingBudget: 2048,
            },
          }
        : {}),
    },
  });

  let response;
  let lastErrText = '';
  let useAdvanced = supportsAdvancedGen;
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      response = await fetchImpl(endpoint, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: JSON.stringify(buildPayload(useAdvanced)),
        signal: AbortSignal.timeout(55000),
      });
      if (response.ok) break;
      lastErrText = await response.text().catch(() => '');
      if (
        response.status === 400 &&
        useAdvanced &&
        /thinking|mediaResolution|responseSchema/i.test(lastErrText) &&
        attempt < 2
      ) {
        useAdvanced = false;
        continue;
      }
      if ((response.status === 503 || response.status === 429) && attempt < 2) {
        await new Promise((r) => setTimeout(r, 1000 * (attempt + 1)));
        continue;
      }
      break;
    } catch (fetchErr) {
      if (attempt < 2) {
        await new Promise((r) => setTimeout(r, 1000 * (attempt + 1)));
        continue;
      }
      const err = new Error(
        `Network error reaching Gemini Vision API: ${fetchErr?.message || fetchErr}`,
      );
      err.code = 'UPSTREAM_NETWORK_ERROR';
      err.statusCode = 502;
      throw err;
    }
  }

  if (!response || !response.ok) {
    const statusCode = response ? response.status : 502;
    const err = new Error(
      `Upstream Vision API error (${statusCode}): ${lastErrText.slice(0, 200)}`,
    );
    err.code = 'UPSTREAM_VISION_ERROR';
    err.statusCode = statusCode >= 500 ? 502 : 400;
    throw err;
  }

  const body = await response.json();
  const textPart =
    body?.candidates?.[0]?.content?.parts
      ?.map((p) => p?.text || '')
      .join('')
      .trim() || '{}';

  let parsed;
  try {
    parsed = JSON.parse(textPart);
  } catch {
    const start = textPart.indexOf('{');
    const end = textPart.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        parsed = JSON.parse(textPart.slice(start, end + 1));
      } catch {
        parsed = {
          items: [],
          uncertaintyNotes: [
            'Model returned an unreadable response; please enter items manually.',
          ],
        };
      }
    } else {
      parsed = { items: [], uncertaintyNotes: ['Model returned an unreadable response; please enter items manually.'] };
    }
  }

  const rawItems = Array.isArray(parsed?.items) ? parsed.items : [];
  const normalizedItems = rawItems.map((item, idx) => normalizeAnalyzedItem(item, idx));
  const rawNotes = Array.isArray(parsed?.uncertaintyNotes)
    ? parsed.uncertaintyNotes.map((n) => String(n).trim()).filter(Boolean)
    : [];

  return {
    requestId,
    provider: `gemini:${model}`,
    analyzedAtMs: Date.now(),
    estimateDisclaimer:
      'AI estimates only: portion sizes, hidden cooking oil/ghee, and recipe variations affect true nutrition. Verify and adjust quantities before saving.',
    uncertaintyNotes: rawNotes,
    items: normalizedItems,
  };
}
