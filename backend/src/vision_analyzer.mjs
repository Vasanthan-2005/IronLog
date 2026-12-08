import { normalizeAnalyzedItem } from './nutrition_reference.mjs';

const SYSTEM_PROMPT = `You are a meticulous clinical dietitian and Indian & international culinary nutritionist analyzing a meal photograph.
Return STRICT JSON matching this schema:
{
  "items": [
    {
      "name": "Specific food item (e.g. 'Steamed White Rice', 'Plain Toor Dal', 'Whole Wheat Chapati', 'Grilled Chicken Breast')",
      "quantity": 1.5,
      "unit": "katori" | "piece" | "g" | "ml" | "cup" | "tbsp" | "tsp" | "slice" | "serving",
      "estimatedGrams": 225,
      "caloriesKcal": 292,
      "proteinGrams": 6.1,
      "carbsGrams": 63.4,
      "fatGrams": 0.7,
      "fiberGrams": 0.9,
      "confidence": "high" | "medium" | "low",
      "uncertaintyNote": "Explicit uncertainty note if portion depth, gravy richness, stuffing, or added ghee/oil cannot be visually confirmed"
    }
  ],
  "uncertaintyNotes": [
    "List any ambiguous ingredients, unseen fats (ghee/butter/cooking oil), batter thickness, or plate depth uncertainties"
  ]
}

CRITICAL ACCURACY RULES:
1. NEVER present portion estimates as exact measurements.
2. NEVER silently invent hidden ingredients like butter/ghee/cream/sugar inside a dish unless clearly visible, OR explicitly mention them in uncertaintyNotes/uncertaintyNote as possible unmeasured cooking fat!
3. If multiple distinct items appear on a plate/thali (e.g., rice + dal + subzi + 2 rotis + curd), break each food into a separate item row so the user can edit each portion individually.
4. For unrecognizable or heavily obscured items, set confidence="low" and describe the ambiguity honestly. If the photo does not show food, return {"items": [], "uncertaintyNotes": ["No food items could be clearly identified in this photo."]}.`;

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
    mealHint ? `Expected meal slot: ${mealHint}.` : '',
    contextNote ? `User context note: ${contextNote}.` : '',
    'Estimate visible foods carefully in JSON only.',
  ]
    .filter(Boolean)
    .join(' ');

  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`;

  const payload = {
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
      temperature: 0.2,
      responseMimeType: 'application/json',
    },
  };

  const response = await fetchImpl(endpoint, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });

  if (!response.ok) {
    const errText = await response.text().catch(() => '');
    const err = new Error(
      `Upstream Vision API error (${response.status}): ${errText.slice(0, 200)}`,
    );
    err.code = 'UPSTREAM_VISION_ERROR';
    err.statusCode = response.status >= 500 ? 502 : 400;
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
      parsed = JSON.parse(textPart.slice(start, end + 1));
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
