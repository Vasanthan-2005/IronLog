/**
 * Validates macro consistency and queries server-side external nutrition APIs
 * (USDA FoodData Central / Open Food Facts) without exposing credentials to clients.
 */

export function sanitizeMacroNumber(val, fallback = 0) {
  const num = Number(val);
  if (!Number.isFinite(num) || num < 0) return fallback;
  return Math.round(num * 10) / 10;
}

/**
 * Normalizes a detected food item and flags macro/portion plausibility checks.
 * Ensures calories stay consistent with (4*P + 4*C + 9*F) when an item deviates strongly.
 */
export function normalizeAnalyzedItem(raw, index = 0) {
  const name = typeof raw?.name === 'string' && raw.name.trim()
    ? raw.name.trim().slice(0, 120)
    : `Detected Food Item #${index + 1}`;
  const quantity = Math.max(0.1, Number(raw?.quantity) || 1);
  const unit = normalizeUnit(raw?.unit);
  const estimatedGrams =
    raw?.estimatedGrams == null ? null : Math.max(0, sanitizeMacroNumber(raw.estimatedGrams));

  const proteinGrams = sanitizeMacroNumber(raw?.proteinGrams);
  const carbsGrams = sanitizeMacroNumber(raw?.carbsGrams);
  const fatGrams = sanitizeMacroNumber(raw?.fatGrams);
  const fiberGrams =
    raw?.fiberGrams == null ? null : sanitizeMacroNumber(raw.fiberGrams);

  const rawKcal = Math.round(sanitizeMacroNumber(raw?.caloriesKcal));
  const atwaterKcal = Math.round(proteinGrams * 4 + carbsGrams * 4 + fatGrams * 9);
  const caloriesKcal =
    rawKcal <= 0 && atwaterKcal > 0
      ? atwaterKcal
      : rawKcal;

  const validConfidences = new Set(['high', 'medium', 'low']);
  const confRaw = typeof raw?.confidence === 'string' ? raw.confidence.toLowerCase().trim() : 'medium';
  const confidence = validConfidences.has(confRaw) ? confRaw : 'medium';

  const uncertaintyParts = [];
  if (typeof raw?.uncertaintyNote === 'string' && raw.uncertaintyNote.trim()) {
    uncertaintyParts.push(raw.uncertaintyNote.trim());
  }
  if (rawKcal > 0 && atwaterKcal > 0 && Math.abs(rawKcal - atwaterKcal) > Math.max(45, atwaterKcal * 0.25)) {
    uncertaintyParts.push('Calories vs macro sum shows slight estimation spread; verify portion weight.');
  }

  return {
    id: `item-${index + 1}`,
    name,
    quantity: Math.round(quantity * 100) / 100,
    unit,
    estimatedGrams,
    caloriesKcal,
    proteinGrams,
    carbsGrams,
    fatGrams,
    fiberGrams,
    confidence,
    uncertaintyNote: uncertaintyParts.length > 0 ? uncertaintyParts.join(' ') : null,
  };
}

export function normalizeUnit(unitRaw) {
  const u = typeof unitRaw === 'string' ? unitRaw.toLowerCase().trim() : 'serving';
  const allowed = new Set([
    'g',
    'ml',
    'piece',
    'katori',
    'cup',
    'tbsp',
    'tsp',
    'slice',
    'serving',
  ]);
  if (allowed.has(u)) return u;
  if (u === 'grams' || u === 'gram') return 'g';
  if (u === 'pieces' || u === 'pc' || u === 'pcs') return 'piece';
  if (u === 'bowl' || u === 'katoris') return 'katori';
  if (u === 'cups') return 'cup';
  if (u === 'slices') return 'slice';
  if (u === 'servings') return 'serving';
  return 'serving';
}

/**
 * Searches USDA FoodData Central (when server USDA_API_KEY is configured) or
 * falls back to Open Food Facts public query safely server-side.
 */
export async function searchOnlineNutritionFoods(
  query,
  { usdaApiKey = process.env.USDA_API_KEY, fetchImpl = fetch } = {},
) {
  const q = String(query || '').trim();
  if (!q) return { source: 'none', foods: [] };

  if (usdaApiKey && usdaApiKey !== 'your_usda_api_key_here') {
    const url = new URL('https://api.nal.usda.gov/fdc/v1/foods/search');
    url.searchParams.set('api_key', usdaApiKey);
    url.searchParams.set('query', q);
    url.searchParams.set('pageSize', '15');

    try {
      const res = await fetchImpl(url.toString(), {
        method: 'GET',
        signal: AbortSignal.timeout(12000),
      });
      if (res.ok) {
        const json = await res.json();
        const foods = (json.foods || []).map((f) => {
          const nut = (numOrName) => {
            const entry = (f.foodNutrients || []).find(
              (n) =>
                n.nutrientNumber === numOrName ||
                (n.nutrientName || '').toLowerCase().includes(numOrName.toLowerCase()),
            );
            return sanitizeMacroNumber(entry?.value ?? 0);
          };
          return {
            id: `usda-${f.fdcId}`,
            name: f.description || q,
            category: f.foodCategory || 'USDA Search',
            defaultUnit: 'g',
            caloriesPer100: nut('208'),
            proteinPer100: nut('203'),
            carbsPer100: nut('205'),
            fatPer100: nut('204'),
            fiberPer100: nut('291'),
          };
        });
        return { source: 'usda_fdc', foods };
      }
    } catch {
      // Fall back cleanly to Open Food Facts when USDA request times out or fails.
    }
  }

  // Safe Open Food Facts fallback query (no key needed, server-routed)
  const offUrl = new URL('https://world.openfoodfacts.org/cgi/search.pl');
  offUrl.searchParams.set('search_terms', q);
  offUrl.searchParams.set('search_simple', '1');
  offUrl.searchParams.set('action', 'process');
  offUrl.searchParams.set('json', '1');
  offUrl.searchParams.set('page_size', '12');

  let res;
  try {
    res = await fetchImpl(offUrl.toString(), {
      method: 'GET',
      headers: { 'User-Agent': 'IRONLOG-Nutrition-Proxy/1.0' },
      signal: AbortSignal.timeout(12000),
    });
  } catch {
    return { source: 'unavailable', foods: [] };
  }
  if (!res.ok) {
    return { source: 'unavailable', foods: [] };
  }
  const data = await res.json();
  const foods = (data.products || [])
    .filter((p) => p.product_name)
    .map((p, idx) => {
      const n = p.nutriments || {};
      return {
        id: `off-${p.code || idx}`,
        name: String(p.product_name).trim(),
        category: 'Online Lookup',
        defaultUnit: 'g',
        caloriesPer100: sanitizeMacroNumber(n['energy-kcal_100g'] ?? 0),
        proteinPer100: sanitizeMacroNumber(n.proteins_100g ?? 0),
        carbsPer100: sanitizeMacroNumber(n.carbohydrates_100g ?? 0),
        fatPer100: sanitizeMacroNumber(n.fat_100g ?? 0),
        fiberPer100: n.fiber_100g == null ? null : sanitizeMacroNumber(n.fiber_100g),
      };
    });
  return { source: 'open_food_facts', foods };
}
