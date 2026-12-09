import {
  deduplicateAnalyzedItems,
  normalizeAnalyzedItem,
} from './nutrition_reference.mjs';
import { CATALOG_PROMPT_GUIDE } from './verified_food_densities.mjs';

const SYSTEM_PROMPT = `You are a clinical dietitian and Indian & international spatial food photometrist analyzing a meal photograph.

VERIFIED REFERENCE CATALOG (ID: Name · per 100g/100ml + typical unit weight):
${CATALOG_PROMPT_GUIDE}

SPATIAL PORTION ESTIMATION, RAW-VS-COOKED & MULTI-ITEM RULES (CRITICAL):
1. SCAN ALL REGIONS WITHOUT MISSING OR DUPLICATING:
   - Inspect the entire plate, bowls/katoris, side cups (chutney, sambar, raita, salad), and glasses systematically.
   - List every distinct food item present so no side item or garnish macro is dropped.
   - NEVER output duplicate rows for the same food/preparation on one plate (e.g., two cut egg halves = ONE item "Whole Egg (Boiled)" with quantity 1 and ~50g; multiple pieces of identical chicken dry roast = ONE combined item).
2. DISTINGUISH RAW vs COOKED PREPARATION STATES STRICTLY:
   - Never apply dry/raw calorie densities to hydrated cooked grains/legumes/soya or vice versa (cooked rice ~130 kcal/100g vs raw ~356 kcal/100g; boiled & squeezed soya chunks ~104 kcal/100g vs dry ~345 kcal/100g; cooked dal ~112 kcal/100g vs dry ~343 kcal/100g).
   - Always specify the preparationState: raw, steamed, boiled, grilled, pan_roasted, curry, gravy, stir_fried_poriyal, deep_fried, mixed_cooked.
   - Account accurately for regional South/North Indian cooking fat & coconut in Tamil dishes (poriyal, kootu, varuval/roast, coconut chutney, sambar, kozhi kulambu, biryani, kothu parotta, dosa/uttapam ghee/oil, pongal).
3. COUNT DISCRETE PIECES & USE VISUAL METRIC ANCHORS:
   - 2 egg yolk halves = 1 whole boiled egg (~50g edible); 3-4 guava/apple quarters = 1 small/medium fruit (~90g edible).
   - Reference scales: dinner plate (~25-27cm diameter), 1 steel katori (~150ml volume; holds ~115-125g cooked white rice, ~140-150g dal/sambar/curd rice), 1 tbsp = 15ml, thin cucumber round ~6g, carrot coin ~6g, sliced bhindi ~3.5g, boneless roasted chicken bite ~12-16g, home idli ~45g, thin chapati/phulka ~35g, plain dosa ~80g, parotta ~95g.
4. DO NOT HALLUCINATE OR INFLATE WEIGHTS:
   - Single-layer cooked chicken next to salad on a plate is typically 110-160g cooked unless stacked high.
   - Exclude inedible refuse (peel, seeds, eggshell, bones) when estimating edible grams.
5. GROUNDING & HONEST UNCERTAINTY:
   - Set "referenceId" to the closest ID from the Verified Reference Catalog above (or "custom" if absent), report accurate "caloriesPer100", "proteinPer100", "carbsPer100", "fatPer100", "fiberPer100", and show counting rationale in "visualBasis".
   - State uncertainties explicitly in "uncertaintyNote" and "uncertaintyNotes" whenever hidden oil/ghee, bone-in meat share, coconut thickness, raw-vs-cooked ambiguity, or pile depth cannot be observed; mark confidence "low" or "medium" when ambiguous. If no food is visible, return {"items": [], "uncertaintyNotes": ["No food items could be clearly identified in this photo."]}.`;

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
          preparationState: { type: 'STRING' },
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
  const normalizedRaw = rawItems.map((item, idx) => normalizeAnalyzedItem(item, idx));
  const { items: normalizedItems, totals } = deduplicateAnalyzedItems(normalizedRaw);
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
    totals,
    items: normalizedItems,
  };
}
