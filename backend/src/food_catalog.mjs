import fs from 'node:fs';

/**
 * The food list of the app, written by `flutter test tool/export_foods.dart` in mobile/.
 * Values are per 100 g, or per 100 ml for drinks.
 */
export const FOODS = JSON.parse(fs.readFileSync(new URL('./food_catalog.json', import.meta.url), 'utf8'));

export const FOOD_BY_ID = new Map(FOODS.map((food) => [food.id, food]));

const clean = (text) =>
  String(text || '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();

/** The name without what stands in brackets. */
const shortName = (food) => clean(food.name.replace(/\([^)]*\)/g, ' '));

// What a food is called itself counts more than the other names of another food.
const NAMES = new Map();
const addName = (name, food, own) => {
  if (!name) return;
  const known = NAMES.get(name);
  if (!known || (own && !known.own)) NAMES.set(name, { own, foods: [food] });
  else if (known.own === own && !known.foods.includes(food)) known.foods.push(food);
};
// Nobody means the dry grain or raw meat with "rice" or "mutton" on a plate.
const uncooked = (food) =>
  /\b(raw|dry)\b/i.test(food.name) && ['Rice & Grains', 'Dal & Legumes', 'Eggs, Meat & Soya'].includes(food.category);
for (const food of FOODS) {
  addName(clean(food.name), food, true);
  if (uncooked(food)) continue;
  addName(shortName(food), food, true);
  for (const part of food.name.split(/[/()]/)) addName(clean(part), food, true);
  for (const alias of food.aliases) addName(clean(alias), food, false);
}

/** The food that has exactly this name, if only one has it. */
export function foodByName(name) {
  const known = NAMES.get(clean(name));
  return known?.foods.length === 1 ? known.foods[0] : null;
}

/**
 * The food of the list for what the model said: by its id, else by its name, else by the
 * longest name of a food that is a part of it ("Pepper chicken with onions"). Names that
 * several foods share do not decide.
 */
export function findFood(id, name) {
  const byId = FOOD_BY_ID.get(String(id || '').trim());
  if (byId) return byId;
  const exact = foodByName(name);
  if (exact) return exact;
  const text = ` ${clean(name)} `;
  let best = null;
  let length = 5;
  for (const [known, { foods }] of NAMES) {
    if (foods.length !== 1 || known.length <= length || !text.includes(` ${known} `)) continue;
    best = foods[0];
    length = known.length;
  }
  return best;
}
