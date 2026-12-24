import test from 'node:test';
import assert from 'node:assert/strict';
import { FOODS, FOOD_BY_ID, findFood, foodByName } from '../src/food_catalog.mjs';
import { mergeItems, photoItem } from '../src/photo_items.mjs';
import { SYSTEM_PROMPT } from '../src/photo_prompt.mjs';
import { analyzeFoodPhotoWithGemini } from '../src/vision_analyzer.mjs';

const answer = (value) => async () => ({
  ok: true,
  json: async () => ({ candidates: [{ content: { parts: [{ text: JSON.stringify(value) }] } }] }),
});
const analyze = (value, more = {}) =>
  analyzeFoodPhotoWithGemini({ imageBase64: 'aW1n', mimeType: 'image/jpeg', requestId: 'r', apiKey: 'test-key', fetchImpl: answer(value), ...more });

test('the food list is complete and without contradictions', () => {
  assert.ok(FOODS.length > 340);
  assert.equal(FOOD_BY_ID.size, FOODS.length, 'every id is used once');
  assert.equal(new Set(FOODS.map((f) => f.name.toLowerCase())).size, FOODS.length, 'every name is used once');
  for (const food of FOODS) {
    assert.ok(food.source, food.id);
    assert.ok(food.gramsPerUnit[food.unit] > 0, food.id);
    if (food.kcalLow != null) assert.ok(food.kcalLow <= food.kcal && food.kcal <= food.kcalHigh, food.id);
    for (const id of food.looksLike ?? []) assert.ok(FOOD_BY_ID.has(id), `${food.id} looks like ${id}`);
  }
});

test('the dishes that have to be recognized are in the list and are not mixed up', () => {
  const expected = {
    Idli: /idli/i, 'Plain dosa': /plain dosa/i, 'Masala dosa': /masala dosa/i, 'Ven pongal': /pongal/i, Upma: /upma/i,
    Sambar: /sambar/i, Rasam: /rasam/i, 'Curd rice': /curd rice/i, 'Lemon rice': /lemon rice/i, 'Tamarind rice': /tamarind|puliyo/i,
    'Chicken biryani': /chicken biryani/i, 'Mutton biryani': /mutton biryani/i, 'Chicken 65': /chicken 65/i, Parotta: /parotta/i,
    Chapati: /chapati/i, Poori: /poori/i, Appam: /appam/i, Puttu: /puttu/i,
  };
  for (const [name, pattern] of Object.entries(expected)) {
    const food = findFood('custom', name);
    assert.ok(food, `${name} is missing`);
    assert.match(food.name, pattern, `${name} became ${food.name}`);
    assert.ok(SYSTEM_PROMPT.includes(food.id), `${food.id} is not offered to the model`);
  }
  assert.equal(findFood('custom', 'Pepper chicken with onions')?.id, 'food-pepper-chicken');
  assert.equal(findFood('custom', 'Rice'), null, 'a word that fits many foods decides nothing');
  assert.equal(foodByName('completely unknown thing'), null);
});

test('calories come from the food list and not from the model', () => {
  const egg = photoItem({ name: 'Boiled Egg', id: 'food-boiled-egg', seen: 'two halves side by side', quantity: 1, unit: 'piece', grams: 50, confidence: 'high', per100: { kcal: 900, protein: 1, carbs: 1, fat: 99 } });
  assert.equal(egg.caloriesKcal, 78);
  assert.equal(egg.proteinGrams, 6.3);
  assert.equal(egg.referenceId, 'food-boiled-egg');
  assert.equal(egg.visualBasis, 'two halves side by side');
  assert.ok(egg.caloriesLow < 78 && egg.caloriesHigh > 78, 'also a clear food has a range');
});

test('the range grows with the uncertainty', () => {
  const item = (confidence, low, high) => photoItem({ name: 'Chicken Biryani', id: 'food-chicken-biryani', quantity: 1, unit: 'serving', grams: 300, gramsLow: low, gramsHigh: high, confidence });
  const width = (i) => (i.caloriesHigh - i.caloriesLow) / i.caloriesKcal;
  assert.ok(width(item('high', 290, 310)) < width(item('medium', 290, 310)));
  assert.ok(width(item('medium', 290, 310)) < width(item('low', 290, 310)));
  assert.ok(width(item('high', 290, 310)) < width(item('high', 200, 450)));
});

test('the name wins when name and id are different foods, and both are offered', () => {
  const item = photoItem({ name: 'Masala Dosa', id: 'food-chapati-phulka', quantity: 1, unit: 'piece', grams: 150, confidence: 'high', alternatives: ['food-does-not-exist'] });
  assert.match(item.name, /Masala Dosa/);
  assert.equal(item.confidence, 'medium');
  assert.deepEqual(item.alternatives, ['food-chapati-phulka']);
});

test('dishes that look alike on a photo are never called certain, and the other one is offered', () => {
  const read = (id, more = {}) => photoItem({ name: FOOD_BY_ID.get(id).name, id, quantity: 1, unit: 'serving', grams: 250, confidence: 'high', ...more });
  for (const [one, other] of [['food-puliyodharai', 'food-tomato-rice'], ['food-chicken-biryani', 'food-mutton-biryani']]) {
    assert.ok(read(one).alternatives.includes(other), `${one} offers ${other}`);
    assert.ok(read(other).alternatives.includes(one), `${other} offers ${one}`);
  }
  // A plain dosa could hold a filling that cannot be seen: that changes the calories a lot.
  const folded = read('food-plain-dosa', { unit: 'piece', grams: 90, alternatives: ['food-masala-dosa'] });
  assert.equal(folded.confidence, 'medium');
  assert.deepEqual(folded.alternatives, ['food-masala-dosa']);
  // A dish with nearly the same calories changes nothing.
  const [same, twin] = FOODS.flatMap((a) => FOODS.filter((b) => b !== a && b.unit === a.unit && b.kcal === a.kcal && b.gramsPerUnit[b.unit] === a.gramsPerUnit[a.unit]).map((b) => [a, b]))[0];
  assert.equal(read(same.id, { unit: same.unit, grams: same.gramsPerUnit[same.unit], alternatives: [twin.id] }).confidence, 'high');
  // What the food list does not have, or the food itself, is no choice.
  assert.deepEqual(read('food-boiled-egg', { alternatives: ['food-boiled-egg', 'food-unknown'] }).alternatives, []);
});

test('impossible amounts are corrected', () => {
  const idli = photoItem({ name: 'Idli', id: findFood('', 'idli').id, quantity: 3, unit: 'piece', grams: 900, confidence: 'high' });
  assert.ok(idli.estimatedGrams < 350, `${idli.estimatedGrams} g for 3 idlis`);
  assert.equal(idli.confidence, 'medium');
  const missing = photoItem({ name: 'Idli', quantity: 2, unit: 'pieces' });
  assert.ok(missing.estimatedGrams > 60 && missing.estimatedGrams < 140);
});

test('a food outside the list stays a marked guess with possible values', () => {
  const item = photoItem({ name: 'Sushi platter', id: 'custom', quantity: 1, unit: 'serving', grams: 200, confidence: 'high', per100: { kcal: 5000, protein: 60, carbs: 80, fat: 60 } });
  assert.equal(item.referenceId, null);
  assert.equal(item.referenceSource, null);
  assert.equal(item.confidence, 'medium');
  assert.ok(item.proteinGrams + item.carbsGrams + item.fatGrams <= 201);
  assert.ok(item.caloriesKcal <= 1800);
  assert.ok(item.caloriesHigh - item.caloriesLow >= item.caloriesKcal * 0.7);
});

test('a food that was named twice becomes one, and the totals are the sum of the foods', () => {
  const chicken = (grams) => photoItem({ name: 'Chicken 65', id: 'food-chicken-65', quantity: 4, unit: 'piece', grams, confidence: 'high' });
  const { items, totals } = mergeItems([chicken(80), photoItem({ name: 'Curd rice', id: 'food-curd-rice', quantity: 1, unit: 'katori', grams: 150 }), chicken(60)]);
  assert.equal(items.length, 2);
  assert.equal(items[0].quantity, 8);
  assert.equal(items[0].estimatedGrams, 140);
  assert.equal(totals.caloriesKcal, items[0].caloriesKcal + items[1].caloriesKcal);
  assert.ok(totals.caloriesLow < totals.caloriesKcal && totals.caloriesKcal < totals.caloriesHigh);
});

test('a South Indian meal is read food by food, with notes about what cannot be seen', async () => {
  const result = await analyze({
    items: [
      { seen: 'white heap', name: 'Steamed White Rice', id: 'food-white-rice-cooked', alternatives: [], confidence: 'high', quantity: 2, unit: 'katori', grams: 240, gramsLow: 200, gramsHigh: 300 },
      { seen: 'orange gravy with drumstick', name: 'Sambar', id: 'food-sambar', alternatives: ['food-rasam'], confidence: 'high', quantity: 1, unit: 'katori', grams: 150, gramsLow: 120, gramsHigh: 170, unsure: 'amount of oil' },
      { seen: 'golden roll', name: 'Plain Dosa', id: findFood('', 'plain dosa').id, alternatives: [findFood('', 'masala dosa').id], confidence: 'medium', quantity: 1, unit: 'piece', grams: 80, gramsLow: 70, gramsHigh: 100 },
    ],
    notes: ['The bottom of the bowl is hidden.'],
  });
  assert.equal(result.items.length, 3);
  assert.equal(result.items[1].uncertaintyNote, 'amount of oil');
  assert.equal(result.items[2].alternatives.length, 1);
  assert.deepEqual(result.uncertaintyNotes, ['The bottom of the bowl is hidden.']);
  assert.match(result.estimateDisclaimer, /estimated/);
});

test('a photo without food gives no foods', async () => {
  const result = await analyze({ items: [], notes: ['There is no food on this photo.'] });
  assert.deepEqual(result.items, []);
  assert.equal(result.totals.caloriesKcal, 0);
});

test('a busy photo service is asked again, and then said in plain words', async () => {
  let calls = 0;
  const busy = async () => { calls += 1; return { ok: false, status: 429, text: async () => 'quota' }; };
  await assert.rejects(analyze(null, { fetchImpl: busy }), (error) => {
    assert.match(error.message, /try again in a minute/);
    assert.equal(error.statusCode, 502);
    return true;
  });
  assert.equal(calls, 3);
});
