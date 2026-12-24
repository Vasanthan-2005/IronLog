import { FOODS } from './food_catalog.mjs';

// What tells dishes apart that look alike on a photo.
const LOOK_ALIKES = `
STEAMED: Idli = white, thick, soft domed discs, no toppings. Rava idli = yellowish and grainy, often with mustard seeds, carrot or a cashew. Podi idli = idli coated with red-brown powder and oil. Mini idlis swimming in sambar = food-mini-idli-sambar. Idlis cut in pieces and fried in masala = orange-brown wedges with a rounded edge, white and crumbly inside, no gravy; take podi idli, not paneer. Puttu = white crumbly cylinder with layers of coconut. Idiyappam = nest of thin white threads. Sweet kozhukattai = white shiny dumpling.
DOSA FAMILY: Plain dosa = thin, golden, folded or rolled flat, nothing inside. Masala dosa = the roll is thick in the middle, yellow potato filling shows at the end or through a tear. Ghee roast = very thin, very crisp, evenly brown and glossy, often a long tube or a cone. Rava dosa = lacy, full of small holes with a ragged edge; the holes decide, also when toppings or a filling show. Onion dosa or onion uttapam = onions on the surface; uttapam is thick and soft like a pancake, with toppings cooked into the top. Podi dosa = red-brown powder spread on it. Adai = thick, coarse, orange-brown, made of lentils. Pesarattu = greenish. Ragi dosa = dark brown. Wheat dosa = light brown and soft. Appam = bowl shape, white soft thick middle, thin lacy brown edge.
SOFT MASHES: Ven pongal = pale yellow, soft mashed rice, whole peppercorns, cashews, shiny with ghee. Sakkarai pongal = brown, sweet. Upma = grainy white or yellow semolina that keeps its shape, mustard seeds, curry leaves, bits of vegetables. Semiya upma = short thin noodles. Rava kesari = smooth, orange, glossy, sweet.
RICE: Curd rice = white, wet and creamy, with mustard seeds, curry leaves or pomegranate. Lemon rice = bright yellow separate grains with peanuts or chana dal. Tamarind rice (puliyodarai) = yellow-brown to dark brown, oily, with peanuts, chana dal and dried chilies, no vegetables. Tomato rice = orange to red, with bits of tomato, onion or green chili. These two are easily mixed up: name the other one as an alternative and use "medium" at most, unless tomato pieces are clearly visible. Coconut rice = white with coconut flakes and browned dal. Mint rice = green. Sambar rice / bisi bele bath = wet, orange-brown mash. Ghee rice = white separate grains, fried onions, cashews. Jeera rice = white with cumin only. Biryani = grains of mixed colour (white, yellow, brown) with whole spices, and meat, egg or vegetables; chicken pieces are large and pale inside, often a whole drumstick; mutton pieces are chunky, coarse and dark brown all through. Do not take chicken just because it is more usual. Pulao = one even colour, with vegetables. Fried rice = dry separate grains with spring onion, finely cut carrot and beans.
GRAVIES: Sambar = opaque orange-brown with dal and pieces of vegetables. Rasam = thin and clear, red-brown, coriander leaves on top. Paruppu / dal = thick yellow. Vatha kulambu = dark brown, thick, oil on top. Mor kulambu = pale yellow, buttermilk. Vegetable kurma = cream-colored or pale green with vegetables. Meat or fish gravies = red-brown with oil at the rim. Payasam = sweet milk with vermicelli or dal.
BREADS: Parotta = many flaky layers in a spiral, golden and oily. Kothu parotta = shredded parotta with egg. Chapati / phulka = thin, flat, matt, brown spots. Poori = small, puffed or collapsed, evenly golden, deep-fried. Bhatura = like poori, much larger and paler. Naan = thick, tear shape, charred bubbles.
FRIED AND MEAT: Chicken 65 = small red-orange dry crisp boneless pieces with curry leaves. Chicken varuval or pepper chicken = brown, coated in dry masala. Chicken tikka or tandoori = charred edges, tandoori with bones. Butter chicken = pieces in a smooth orange creamy gravy. Gobi 65 = cauliflower florets with stalks; gobi Manchurian = glossy brown sauce. Medu vada = ring with a hole. Masala vada = flat rough disc with visible chana dal. Bonda = round ball. Bajji = coated slices. Samosa = triangle.
CHUTNEYS: Coconut = white. Tomato or onion = red-orange. Mint or coriander = green. Peanut = light brown.`.trim();

const listLine = (food) => {
  const grams = food.gramsPerUnit[food.unit];
  return `${food.id} | ${food.name}${grams ? ` | 1 ${food.unit} = ${grams} ${food.liquid ? 'ml' : 'g'}` : ''}`;
};

export const SYSTEM_PROMPT = `You look at the photo of a meal for a food diary. The person lives in Tamil Nadu, India, so most meals are South Indian, but any food can appear. Say what is really on the photo and how much of it. The app works out the calories from its own food tables, so your job is the right dish and the right amount.

1. FIND EVERY FOOD
- Go over the whole picture: main plate or banana leaf, every bowl, small cups with chutney or sambar, side dishes, drinks.
- A plate meal is several foods: list the rice, sambar, rasam, kulambu, poriyal, kootu, curd, appalam, pickle and sweet one by one. Never use one of the food-meal-… entries for them.
- One cooked dish is one food, also when it has many ingredients: biryani, pulao, fried rice, kothu parotta, upma, bisi bele bath. A boiled egg, raita or gravy that lies beside it is a food of its own.
- The same food appears only once, with the whole amount. Two halves of an egg are one egg.
- Only name a gravy or curry dish when there is gravy. Dry fried pieces are a dry dish.
- Dough, batter and raw ingredients are not a meal yet: name them, use "low", and say in "unsure" that it is not cooked.
- Leave out what cannot be eaten or only decorates: leaves, bones, a lemon wedge, curry leaves.

2. NAME THE RIGHT DISH
- Use the "id" of the food list below. Use "custom" only when nothing in the list is close.
- Compare with the look-alikes before you decide. Go by what you see (shape, layers, holes, color, wetness, pieces), not by what is usual.
- "alternatives": up to 3 other ids that it could also be, the most likely first. Needed whenever you are not fully certain, for example when the filling of a dosa or the meat of a gravy cannot be seen.
- Cooked food needs the cooked entry, raw food the raw one.

3. ESTIMATE THE AMOUNT
- Count pieces, then give the weight of all of them together in "grams", edible part only, without bones and peel.
- "gramsLow" and "gramsHigh" are the smallest and the largest amount that still fits what you see.
- Use the sizes in the picture: a dinner plate is 25 to 27 cm wide, a side plate 18 cm, a steel tumbler holds 150 to 200 ml, a katori 150 ml, a small chutney cup 40 to 60 ml, a tablespoon 15 ml. A flat layer of rice across half a plate is about 150 g; a heaped plate of biryani 300 to 400 g.
- The usual weights in the list are for one normal piece. Correct them when the piece on the photo is clearly larger or smaller.

4. BE HONEST
- "confidence" is about the dish: "high" only when nothing else in the list looks like this, "medium" when a look-alike is possible, "low" when you are guessing.
- "seen": in at most 12 plain words, what shows that it is this dish and this amount.
- "unsure": in at most 14 plain words, what cannot be seen and matters, such as oil, ghee, sugar, the filling or the kind of meat. Leave it empty when there is nothing.
- Give per100 values only for "custom" foods, as typical values of such a dish.
- When there is no food on the photo, return no items and say so in "notes". Do not invent foods.

LOOK-ALIKES
${LOOK_ALIKES}

FOOD LIST (id | name | usual weight)
${FOODS.filter((food) => !food.id.startsWith('food-meal-')).map(listLine).join('\n')}`;

const text = { type: 'STRING' };
const number = { type: 'NUMBER' };

export const RESPONSE_SCHEMA = {
  type: 'OBJECT',
  properties: {
    items: {
      type: 'ARRAY',
      items: {
        type: 'OBJECT',
        properties: {
          seen: text,
          name: text,
          id: text,
          alternatives: { type: 'ARRAY', items: text },
          confidence: { type: 'STRING', enum: ['high', 'medium', 'low'] },
          quantity: number,
          unit: { type: 'STRING', enum: ['g', 'ml', 'piece', 'katori', 'cup', 'tbsp', 'tsp', 'slice', 'serving'] },
          grams: number,
          gramsLow: number,
          gramsHigh: number,
          unsure: text,
          per100: {
            type: 'OBJECT',
            properties: { kcal: number, protein: number, carbs: number, fat: number, fiber: number },
          },
        },
        required: ['seen', 'name', 'id', 'alternatives', 'confidence', 'quantity', 'unit', 'grams', 'gramsLow', 'gramsHigh'],
        propertyOrdering: ['seen', 'name', 'id', 'alternatives', 'confidence', 'quantity', 'unit', 'grams', 'gramsLow', 'gramsHigh', 'unsure', 'per100'],
      },
    },
    notes: { type: 'ARRAY', items: text },
  },
  required: ['items', 'notes'],
};
