import { findVerifiedReferenceFood } from './verified_food_densities.mjs';

/**
 * Validates macro consistency and queries server-side external nutrition APIs
 * (USDA FoodData Central / Open Food Facts) without exposing credentials to clients.
 */

export function sanitizeMacroNumber(val, fallback = 0) {
  const num = Number(val);
  if (!Number.isFinite(num) || num < 0) return fallback;
  return Math.round(num * 10) / 10;
}

const r1 = (n) => Math.round(n * 10) / 10;

// Categories where whole/unmodified foods should strictly use verified reference macro densities
const STRICT_REFERENCE_CATEGORIES = new Set([
  'Fruits, Nuts & Fats',
  'Vegetables & Salad',
  'Dairy & Protein',
]);

/**
 * Normalizes a detected food item, grounds macros against IronLog's verified
 * IFCT 2017 / USDA / Recipe reference table when matched, and validates (4*P + 4*C + 9*F).
 */
export function normalizeAnalyzedItem(raw, index = 0) {
  const name = typeof raw?.name === 'string' && raw.name.trim()
    ? raw.name.trim().slice(0, 120)
    : `Detected Food Item #${index + 1}`;
  let quantity = Math.max(0.1, Number(raw?.quantity) || 1);
  const unit = normalizeUnit(raw?.unit);
  let estimatedGrams =
    raw?.estimatedGrams == null ? null : Math.max(0, sanitizeMacroNumber(raw.estimatedGrams));

  const visualBasis = typeof raw?.visualBasis === 'string' && raw.visualBasis.trim()
    ? raw.visualBasis.trim().slice(0, 220)
    : null;

  const matchedRef = findVerifiedReferenceFood(raw?.referenceId, name);
  if ((estimatedGrams == null || estimatedGrams <= 0) && matchedRef) {
    const unitKey = unit === 'g' || unit === 'ml' ? null : unit;
    const perUnit =
      (unitKey && matchedRef.gramsPerUnit?.[unitKey]) ||
      matchedRef.gramsPerUnit?.[matchedRef.defaultUnit];
    if (perUnit) {
      estimatedGrams = r1(quantity * perUnit);
    } else if (unit === 'g' || unit === 'ml') {
      estimatedGrams = r1(quantity);
    }
  }

  let proteinGrams = sanitizeMacroNumber(raw?.proteinGrams);
  let carbsGrams = sanitizeMacroNumber(raw?.carbsGrams);
  let fatGrams = sanitizeMacroNumber(raw?.fatGrams);
  let fiberGrams =
    raw?.fiberGrams == null ? null : sanitizeMacroNumber(raw.fiberGrams);
  let caloriesKcal = Math.round(sanitizeMacroNumber(raw?.caloriesKcal));
  let referenceSource = null;
  const uncertaintyParts = [];
  if (typeof raw?.uncertaintyNote === 'string' && raw.uncertaintyNote.trim()) {
    uncertaintyParts.push(raw.uncertaintyNote.trim());
  }

  if (matchedRef && estimatedGrams != null && estimatedGrams > 0) {
    const factor = estimatedGrams / 100.0;
    const rawHasCustomOilOrPrep =
      !STRICT_REFERENCE_CATEGORIES.has(matchedRef.category) &&
      Number.isFinite(Number(raw?.fatPer100)) &&
      Number(raw.fatPer100) > matchedRef.f + 2.0;

    if (!rawHasCustomOilOrPrep) {
      caloriesKcal = Math.round(matchedRef.kcal * factor);
      proteinGrams = r1(matchedRef.p * factor);
      carbsGrams = r1(matchedRef.c * factor);
      fatGrams = r1(matchedRef.f * factor);
      fiberGrams = matchedRef.fib == null ? null : r1(matchedRef.fib * factor);
      referenceSource = `${matchedRef.sourceName} (${matchedRef.id})`;
    } else {
      // Keep visible frying/curry fat while grounding protein density if wildly off
      const llmP100 = Number(raw?.proteinPer100);
      if (Number.isFinite(llmP100) && llmP100 > 0) {
        proteinGrams = r1(Math.min(matchedRef.p + 2, Math.max(matchedRef.p * 0.75, llmP100)) * factor);
      } else {
        proteinGrams = r1(matchedRef.p * factor);
      }
      const c100 = Number.isFinite(Number(raw?.carbsPer100)) ? Number(raw.carbsPer100) : matchedRef.c;
      const f100 = Math.min(85, Math.max(0, Number(raw.fatPer100)));
      carbsGrams = r1(Math.max(0, c100) * factor);
      fatGrams = r1(f100 * factor);
      fiberGrams = matchedRef.fib == null ? null : r1(matchedRef.fib * factor);
      caloriesKcal = Math.round(proteinGrams * 4 + carbsGrams * 4 + fatGrams * 9);
      referenceSource = `${matchedRef.sourceName} (${matchedRef.id}, cooking-fat adjusted)`;
    }
  } else if (
    estimatedGrams != null &&
    estimatedGrams > 0 &&
    Number(raw?.caloriesPer100) > 0 &&
    (Number(raw?.proteinPer100) > 0 || Number(raw?.carbsPer100) > 0 || Number(raw?.fatPer100) > 0)
  ) {
    // Re-compute strictly from per100 * estimatedGrams / 100 and clamp within physical 100g density bounds
    let p100 = sanitizeMacroNumber(raw.proteinPer100);
    let c100 = sanitizeMacroNumber(raw.carbsPer100);
    let f100 = sanitizeMacroNumber(raw.fatPer100);
    let fib100 = raw.fiberPer100 != null ? sanitizeMacroNumber(raw.fiberPer100) : null;

    const macroSum100 = p100 + c100 + f100;
    if (macroSum100 > 100.0) {
      const clampScale = 100.0 / macroSum100;
      p100 = r1(p100 * clampScale);
      c100 = r1(c100 * clampScale);
      f100 = r1(f100 * clampScale);
      if (fib100 != null) fib100 = r1(Math.min(fib100, c100));
      uncertaintyParts.push(
        'Macro density exceeded 100g per 100g and was normalized; verify portion.',
      );
    }

    const factor = estimatedGrams / 100.0;
    proteinGrams = r1(p100 * factor);
    carbsGrams = r1(c100 * factor);
    fatGrams = r1(f100 * factor);
    if (fib100 != null) {
      fiberGrams = r1(fib100 * factor);
    }
    const rawCalPer100 = Math.min(900, sanitizeMacroNumber(raw.caloriesPer100));
    caloriesKcal = Math.round(rawCalPer100 * factor);
  }

  const atwaterKcal = Math.round(proteinGrams * 4 + carbsGrams * 4 + fatGrams * 9);
  if (caloriesKcal <= 0 && atwaterKcal > 0) {
    caloriesKcal = atwaterKcal;
  } else if (
    !referenceSource &&
    caloriesKcal > 0 &&
    atwaterKcal > 0 &&
    Math.abs(caloriesKcal - atwaterKcal) > Math.max(40, atwaterKcal * 0.2)
  ) {
    // Repair severe calorie hallucination when not grounded to a curated IFCT/USDA entry
    caloriesKcal = atwaterKcal;
  }

  const validConfidences = new Set(['high', 'medium', 'low']);
  const confRaw = typeof raw?.confidence === 'string' ? raw.confidence.toLowerCase().trim() : 'medium';
  let confidence = validConfidences.has(confRaw) ? confRaw : 'medium';
  if (!matchedRef && confidence === 'high') {
    // Be transparent: non-catalog composite estimates are inherently medium/low confidence
    confidence = 'medium';
  }
  const prepHint = typeof raw?.preparationState === 'string' && raw.preparationState.trim()
    ? raw.preparationState.trim()
    : null;
  if (!matchedRef && prepHint && /ambiguous|unknown|unclear|raw.*cooked/i.test(prepHint)) {
    confidence = 'low';
  }

  if (!referenceSource && caloriesKcal > 0 && atwaterKcal > 0 && Math.abs(caloriesKcal - atwaterKcal) > Math.max(45, atwaterKcal * 0.25)) {
    uncertaintyParts.push('Calories vs macro sum shows slight estimation spread; verify portion weight.');
  }

  return {
    id: `item-${index + 1}`,
    name,
    referenceId: matchedRef ? matchedRef.id : null,
    preparationState: prepHint,
    quantity: Math.round(quantity * 100) / 100,
    unit,
    estimatedGrams,
    caloriesKcal,
    proteinGrams,
    carbsGrams,
    fatGrams,
    fiberGrams,
    confidence,
    visualBasis,
    referenceSource,
    uncertaintyNote: uncertaintyParts.length > 0 ? uncertaintyParts.join(' ') : null,
  };
}

/**
 * Merges duplicate detections (same verified referenceId or identical name+unit)
 * across a single plate response and computes exact meal totals equal to the sum of items.
 */
export function deduplicateAnalyzedItems(items) {
  if (!Array.isArray(items) || items.length === 0) {
    return {
      items: [],
      totals: {
        caloriesKcal: 0,
        proteinGrams: 0,
        carbsGrams: 0,
        fatGrams: 0,
        fiberGrams: 0,
      },
    };
  }

  const merged = [];
  const keyToIndex = new Map();

  for (const item of items) {
    if (!item || !item.name) continue;
    const normName = String(item.name)
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, ' ')
      .trim();
    const prep = String(item.preparationState || '').toLowerCase().trim();
    const dedupKey = item.referenceId
      ? `ref:${item.referenceId}|${item.unit}|${prep}`
      : `name:${normName}|${item.unit}|${prep}`;

    const existingIdx = keyToIndex.get(dedupKey);
    if (existingIdx == null) {
      keyToIndex.set(dedupKey, merged.length);
      merged.push({ ...item });
      continue;
    }

    const prev = merged[existingIdx];
    const nextQty = Math.round(((prev.quantity || 0) + (item.quantity || 0)) * 100) / 100;
    const nextGrams =
      prev.estimatedGrams != null || item.estimatedGrams != null
        ? r1((prev.estimatedGrams || 0) + (item.estimatedGrams || 0))
        : null;
    const nextP = r1((prev.proteinGrams || 0) + (item.proteinGrams || 0));
    const nextC = r1((prev.carbsGrams || 0) + (item.carbsGrams || 0));
    const nextF = r1((prev.fatGrams || 0) + (item.fatGrams || 0));
    const nextFib =
      prev.fiberGrams != null || item.fiberGrams != null
        ? r1((prev.fiberGrams || 0) + (item.fiberGrams || 0))
        : null;
    const nextCal = Math.round((prev.caloriesKcal || 0) + (item.caloriesKcal || 0));
    const bases = [prev.visualBasis, item.visualBasis].filter(Boolean);
    const notes = [prev.uncertaintyNote, item.uncertaintyNote].filter(Boolean);

    merged[existingIdx] = {
      ...prev,
      quantity: nextQty,
      estimatedGrams: nextGrams,
      caloriesKcal: nextCal,
      proteinGrams: nextP,
      carbsGrams: nextC,
      fatGrams: nextF,
      fiberGrams: nextFib,
      visualBasis: [...new Set(bases)].join('; ') || prev.visualBasis,
      uncertaintyNote: [...new Set(notes)].join(' ') || prev.uncertaintyNote,
    };
  }

  const finalItems = merged.map((it, idx) => ({
    ...it,
    id: `item-${idx + 1}`,
  }));

  const totals = {
    caloriesKcal: finalItems.reduce((s, it) => s + Math.round(it.caloriesKcal || 0), 0),
    proteinGrams: r1(finalItems.reduce((s, it) => s + (it.proteinGrams || 0), 0)),
    carbsGrams: r1(finalItems.reduce((s, it) => s + (it.carbsGrams || 0), 0)),
    fatGrams: r1(finalItems.reduce((s, it) => s + (it.fatGrams || 0), 0)),
    fiberGrams: r1(finalItems.reduce((s, it) => s + (it.fiberGrams || 0), 0)),
  };

  return { items: finalItems, totals };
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
