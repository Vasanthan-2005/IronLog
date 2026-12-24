import { FOOD_BY_ID, findFood, foodByName } from './food_catalog.mjs';

const r1 = (n) => Math.round(n * 10) / 10;
const positive = (value) => {
  const n = Number(value);
  return Number.isFinite(n) && n > 0 ? n : 0;
};
const sentence = (value, length) => {
  const text = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  return text ? text.slice(0, length) : null;
};

const UNITS = new Set(['g', 'ml', 'piece', 'katori', 'cup', 'tbsp', 'tsp', 'slice', 'serving']);
const UNIT_WORDS = {
  gram: 'g', grams: 'g', pc: 'piece', pcs: 'piece', pieces: 'piece', bowl: 'katori', bowls: 'katori',
  katoris: 'katori', cups: 'cup', slices: 'slice', servings: 'serving', glass: 'cup', plate: 'serving',
};

export function normalizeUnit(value) {
  const unit = String(value || '').toLowerCase().trim();
  return UNITS.has(unit) ? unit : UNIT_WORDS[unit] || 'serving';
}

/** How far the amount on a photo can be off, at least, for how sure the dish is. */
const AMOUNT_ERROR = { high: 0.15, medium: 0.25, low: 0.4 };

// Dishes that a photo often cannot tell apart; the other one is always offered.
const MIXED_UP = new Map([
  ['food-puliyodharai', 'food-tomato-rice'],
  ['food-tomato-rice', 'food-puliyodharai'],
  ['food-chicken-biryani', 'food-mutton-biryani'],
  ['food-mutton-biryani', 'food-chicken-biryani'],
]);

const portionKcal = (food) => (food.kcal * (food.gramsPerUnit?.[food.unit] ?? 100)) / 100;

/** Whether it matters which of the two it is: a usual portion of one has 1.2 times the other's calories. */
const differ = (a, b) => {
  const [low, high] = [portionKcal(a), portionKcal(b)].sort((x, y) => x - y);
  return high > low * 1.2;
};

/**
 * One food on the photo. What it is and how much comes from the photo; what it contains
 * comes from the food list. Only foods that the list does not have use the typical values
 * that the model gives, and are marked as a guess.
 */
export function photoItem(raw, index = 0) {
  const said = sentence(raw?.name, 120);
  let food = findFood(raw?.id ?? raw?.referenceId, said);
  let confidence = ['high', 'medium', 'low'].includes(raw?.confidence) ? raw.confidence : 'medium';
  const alternatives = (Array.isArray(raw?.alternatives) ? raw.alternatives : []).map(String);
  const notes = [sentence(raw?.unsure ?? raw?.uncertaintyNote, 160)].filter(Boolean);

  // The name belongs to one food and the id to another: the name says what was seen.
  const named = foodByName(said);
  if (food && named && named !== food) {
    alternatives.unshift(food.id);
    food = named;
    if (confidence === 'high') confidence = 'medium';
  }
  if (!food && confidence === 'high') confidence = 'medium';
  const mixedUp = MIXED_UP.get(food?.id);
  if (mixedUp && !alternatives.includes(mixedUp)) alternatives.unshift(mixedUp);
  const others = [...new Set(alternatives)].filter((id) => FOOD_BY_ID.has(id) && id !== food?.id).slice(0, 3);
  // "Clearly seen" is not true while it could be a dish with quite different calories.
  if (food && confidence === 'high' && others.some((id) => differ(food, FOOD_BY_ID.get(id)))) confidence = 'medium';

  const quantity = positive(raw?.quantity) || 1;
  const unit = normalizeUnit(raw?.unit);
  const usual = food?.gramsPerUnit?.[unit] ?? null;
  let grams = positive(raw?.grams ?? raw?.estimatedGrams);
  if (!grams) {
    grams = unit === 'g' || unit === 'ml'
      ? quantity
      : quantity * (usual ?? food?.gramsPerUnit?.[food.unit] ?? 100);
  }
  // A piece cannot weigh many times what such a piece weighs.
  if (usual && (unit === 'piece' || unit === 'slice')) {
    const each = grams / quantity;
    const possible = Math.min(usual * 2.2, Math.max(usual * 0.45, each));
    if (possible !== each) {
      grams = possible * quantity;
      if (confidence === 'high') confidence = 'medium';
    }
  }

  const error = AMOUNT_ERROR[confidence];
  const share = (value, from, to) => Math.min(to, Math.max(from, value));
  const less = share(1 - (positive(raw?.gramsLow) || grams) / grams, error, 0.6);
  const more = share((positive(raw?.gramsHigh) || grams) / grams - 1, error, 1);

  let per100;
  let recipeLess = 0.4;
  let recipeMore = 0.4;
  if (food) {
    per100 = food;
    recipeLess = food.kcalLow == null ? 0.05 : 1 - food.kcalLow / food.kcal;
    recipeMore = food.kcalHigh == null ? 0.05 : food.kcalHigh / food.kcal - 1;
  } else {
    per100 = guessedValues(raw?.per100 ?? {
      kcal: raw?.caloriesPer100, protein: raw?.proteinPer100, carbs: raw?.carbsPer100, fat: raw?.fatPer100, fiber: raw?.fiberPer100,
    });
  }

  const factor = grams / 100;
  const calories = per100.kcal * factor;
  return {
    id: `item-${index + 1}`,
    name: food ? food.name : said || `Food ${index + 1}`,
    referenceId: food ? food.id : null,
    quantity: Math.round(quantity * 100) / 100,
    unit,
    estimatedGrams: r1(grams),
    caloriesKcal: Math.round(calories),
    // Amount and recipe vary independently, so their errors do not simply add up.
    caloriesLow: Math.round(calories * Math.max(0.3, 1 - Math.hypot(less, recipeLess))),
    caloriesHigh: Math.round(calories * (1 + Math.hypot(more, recipeMore))),
    proteinGrams: r1(per100.protein * factor),
    carbsGrams: r1(per100.carbs * factor),
    fatGrams: r1(per100.fat * factor),
    fiberGrams: per100.fiber == null ? null : r1(per100.fiber * factor),
    confidence,
    alternatives: others,
    visualBasis: sentence(raw?.seen ?? raw?.visualBasis, 160),
    referenceSource: food ? food.source : null,
    uncertaintyNote: notes.join(' ') || null,
  };
}

/** Typical values for a food that the list does not have, kept within what is possible. */
function guessedValues(raw) {
  let protein = positive(raw?.protein);
  let carbs = positive(raw?.carbs);
  let fat = positive(raw?.fat);
  const sum = protein + carbs + fat;
  if (sum > 100) {
    protein *= 100 / sum;
    carbs *= 100 / sum;
    fat *= 100 / sum;
  }
  const energy = protein * 4 + carbs * 4 + fat * 9;
  const said = positive(raw?.kcal);
  const fits = said > 0 && said <= 900 && (energy === 0 || Math.abs(said - energy) <= Math.max(20, energy * 0.2));
  return { kcal: fits ? said : energy, protein, carbs, fat, fiber: raw?.fiber == null ? null : Math.min(positive(raw.fiber), 60) };
}

const SUMMED = ['estimatedGrams', 'caloriesKcal', 'caloriesLow', 'caloriesHigh', 'proteinGrams', 'carbsGrams', 'fatGrams', 'fiberGrams'];
const WHOLE = new Set(['caloriesKcal', 'caloriesLow', 'caloriesHigh']);
const ORDER = ['high', 'medium', 'low'];

/** Puts a food that was named twice together, and adds up the meal. */
export function mergeItems(items) {
  const merged = new Map();
  for (const item of items) {
    const key = item.referenceId || `${item.name.toLowerCase()}|${item.unit}`;
    const first = merged.get(key);
    if (!first) {
      merged.set(key, { ...item });
      continue;
    }
    const sum = (field) => {
      if (first[field] == null && item[field] == null) return null;
      const total = (first[field] || 0) + (item[field] || 0);
      return WHOLE.has(field) ? Math.round(total) : r1(total);
    };
    const both = Object.fromEntries(SUMMED.map((field) => [field, sum(field)]));
    const sameUnit = first.unit === item.unit;
    const texts = (field) => [...new Set([first[field], item[field]].filter(Boolean))].join(' ') || null;
    merged.set(key, {
      ...first,
      ...both,
      quantity: sameUnit ? Math.round((first.quantity + item.quantity) * 100) / 100 : both.estimatedGrams,
      unit: sameUnit ? first.unit : 'g',
      confidence: ORDER[Math.max(ORDER.indexOf(first.confidence), ORDER.indexOf(item.confidence))],
      alternatives: [...new Set([...first.alternatives, ...item.alternatives])].slice(0, 3),
      visualBasis: texts('visualBasis'),
      uncertaintyNote: texts('uncertaintyNote'),
    });
  }
  const list = [...merged.values()].map((item, i) => ({ ...item, id: `item-${i + 1}` }));
  const total = (field) => list.reduce((sum, item) => sum + (item[field] || 0), 0);
  return {
    items: list,
    totals: {
      caloriesKcal: Math.round(total('caloriesKcal')),
      caloriesLow: Math.round(total('caloriesLow')),
      caloriesHigh: Math.round(total('caloriesHigh')),
      proteinGrams: r1(total('proteinGrams')),
      carbsGrams: r1(total('carbsGrams')),
      fatGrams: r1(total('fatGrams')),
      fiberGrams: r1(total('fiberGrams')),
    },
  };
}
