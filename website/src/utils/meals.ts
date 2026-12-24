// Foods that were saved when the meals still had names keep their place in the day, as in the app.
const NAMED: Record<string, number> = { breakfast: 1, lunch: 2, evening_snacks: 3, snacks: 3, dinner: 4 };

export function mealLabel(category: string | null | undefined): string {
  const text = (category ?? '').toLowerCase().trim();
  const number = /^meal_\d+$/.test(text) ? Number(text.slice(5)) : NAMED[text];
  return `Meal ${number || 1}`;
}
