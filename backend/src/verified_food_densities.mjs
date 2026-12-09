// Auto-synced from IronLog's audited IFCT 2017 / USDA FDC / Recipe catalog.
// Values are per 100g (or 100ml for liquids).

export const VERIFIED_FOOD_CATALOG = [
  {
    "id": "food-white-rice-raw",
    "name": "White Rice (Raw, Milled)",
    "category": "Rice & Grains",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 60,
      "katori": 130,
      "cup": 185
    },
    "kcal": 356,
    "p": 7.9,
    "c": 78.2,
    "f": 0.5,
    "fib": 2.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "raw rice",
      "chawal",
      "arisi",
      "milled rice",
      "rice"
    ]
  },
  {
    "id": "food-white-rice-cooked",
    "name": "Steamed White Rice (Cooked)",
    "category": "Rice & Grains",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 120,
      "cup": 165,
      "serving": 180
    },
    "kcal": 125,
    "p": 2.8,
    "c": 27.4,
    "f": 0.2,
    "fib": 1.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chawal",
      "bhat",
      "sadam",
      "plain rice",
      "rice"
    ]
  },
  {
    "id": "food-brown-rice-raw",
    "name": "Brown Rice (Raw, Long-Grain)",
    "category": "Rice & Grains",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 60,
      "katori": 125,
      "cup": 185
    },
    "kcal": 367,
    "p": 7.5,
    "c": 76.2,
    "f": 3.2,
    "fib": 3.6,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "unpolished rice",
      "raw brown rice",
      "rice"
    ]
  },
  {
    "id": "food-brown-rice-cooked",
    "name": "Brown Rice (Cooked)",
    "category": "Rice & Grains",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 120,
      "cup": 175,
      "serving": 175
    },
    "kcal": 123,
    "p": 2.7,
    "c": 25.6,
    "f": 1.0,
    "fib": 1.6,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "rice",
      "unpolished rice",
      "cooked brown rice"
    ]
  },
  {
    "id": "food-jeera-rice",
    "name": "Jeera Rice",
    "category": "Rice & Grains",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 125,
      "cup": 170,
      "serving": 190
    },
    "kcal": 154,
    "p": 2.7,
    "c": 27.0,
    "f": 3.6,
    "fib": 1.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "cumin rice",
      "jeera chawal",
      "rice"
    ]
  },
  {
    "id": "food-veg-pulao",
    "name": "Vegetable Pulao",
    "category": "Rice & Grains",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 220,
      "katori": 135,
      "cup": 180
    },
    "kcal": 149,
    "p": 3.4,
    "c": 25.2,
    "f": 3.6,
    "fib": 2.3,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "pulav",
      "veg pulao",
      "rice"
    ]
  },
  {
    "id": "food-chicken-biryani",
    "name": "Chicken Biryani (Edible Portion)",
    "category": "Rice & Grains",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 300,
      "cup": 185
    },
    "kcal": 164,
    "p": 8.8,
    "c": 19.7,
    "f": 5.4,
    "fib": 1.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "biriyani",
      "dum biryani",
      "chicken biriyani",
      "biryani"
    ]
  },
  {
    "id": "food-khichdi",
    "name": "Moong Dal Khichdi",
    "category": "Rice & Grains",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 165,
      "serving": 250
    },
    "kcal": 115,
    "p": 4.1,
    "c": 19.7,
    "f": 2.0,
    "fib": 1.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "khichri",
      "dal rice",
      "moong khichdi"
    ]
  },
  {
    "id": "food-poha",
    "name": "Kanda Poha (Flattened Rice)",
    "category": "Rice & Grains",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "serving": 175
    },
    "kcal": 184,
    "p": 3.8,
    "c": 30.2,
    "f": 5.2,
    "fib": 2.1,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "pohay",
      "aval",
      "avalakki",
      "poha"
    ]
  },
  {
    "id": "food-upma",
    "name": "Rava Upma (Semolina)",
    "category": "Rice & Grains",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 140,
      "serving": 200
    },
    "kcal": 144,
    "p": 4.1,
    "c": 21.8,
    "f": 4.2,
    "fib": 3.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "suji upma",
      "rava uppuma",
      "upma"
    ]
  },
  {
    "id": "food-rolled-oats",
    "name": "Rolled Oats (Dry)",
    "category": "Rice & Grains",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 40,
      "cup": 80,
      "tbsp": 10
    },
    "kcal": 382,
    "p": 13.5,
    "c": 68.7,
    "f": 5.9,
    "fib": 10.4,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "oatmeal",
      "oats",
      "rolled oats"
    ]
  },
  {
    "id": "food-chapati-phulka",
    "name": "Whole Wheat Chapati / Phulka (Dry)",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 35,
      "serving": 70
    },
    "kcal": 237,
    "p": 7.9,
    "c": 47.6,
    "f": 1.1,
    "fib": 8.4,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "roti",
      "chapathi",
      "fulka",
      "phulka",
      "wheat roti"
    ]
  },
  {
    "id": "food-tandoori-roti",
    "name": "Tandoori Roti (Dry)",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 50,
      "serving": 100
    },
    "kcal": 247,
    "p": 8.0,
    "c": 50.1,
    "f": 1.0,
    "fib": 7.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "roti",
      "tandoori",
      "whole wheat roti"
    ]
  },
  {
    "id": "food-plain-paratha",
    "name": "Plain Paratha (With Light Ghee)",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 70,
      "serving": 140
    },
    "kcal": 303,
    "p": 7.1,
    "c": 42.8,
    "f": 11.0,
    "fib": 7.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "parantha",
      "paratha"
    ]
  },
  {
    "id": "food-aloo-paratha",
    "name": "Aloo Paratha",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 120,
      "serving": 120
    },
    "kcal": 234,
    "p": 5.4,
    "c": 35.9,
    "f": 7.1,
    "fib": 6.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "stuffed paratha",
      "potato paratha",
      "paratha"
    ]
  },
  {
    "id": "food-idli",
    "name": "Idli (Steamed Rice & Lentil Cake)",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 45,
      "serving": 90
    },
    "kcal": 146,
    "p": 4.5,
    "c": 30.0,
    "f": 0.6,
    "fib": 2.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "steamed idli",
      "idly",
      "idli"
    ]
  },
  {
    "id": "food-plain-dosa",
    "name": "Plain Dosa",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 80,
      "serving": 160
    },
    "kcal": 181,
    "p": 5.3,
    "c": 32.1,
    "f": 3.2,
    "fib": 2.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "dosai",
      "sada dosa",
      "dosa"
    ]
  },
  {
    "id": "food-masala-dosa",
    "name": "Masala Dosa (With Potato Bhaji)",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 175,
      "serving": 175
    },
    "kcal": 159,
    "p": 4.3,
    "c": 27.0,
    "f": 3.5,
    "fib": 2.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "dosai",
      "masala dosai",
      "dosa"
    ]
  },
  {
    "id": "food-uttapam",
    "name": "Onion Vegetable Uttapam",
    "category": "Roti & Tiffin",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 120,
      "serving": 120
    },
    "kcal": 155,
    "p": 4.5,
    "c": 26.9,
    "f": 2.9,
    "fib": 2.7,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "oothappam",
      "uthappam",
      "dosa"
    ]
  },
  {
    "id": "food-whole-wheat-bread",
    "name": "Whole Wheat Bread",
    "category": "Roti & Tiffin",
    "defaultUnit": "slice",
    "gramsPerUnit": {
      "slice": 28,
      "piece": 28,
      "serving": 56
    },
    "kcal": 245,
    "p": 8.4,
    "c": 49.0,
    "f": 2.5,
    "fib": 5.2,
    "dataType": "manufacturerLabel",
    "sourceName": "Commercial Indian Whole Wheat Loaf Label",
    "aliases": [
      "brown bread",
      "atta bread",
      "whole wheat bread"
    ]
  },
  {
    "id": "food-toor-dal-dry",
    "name": "Toor / Arhar Dal (Dry, Split)",
    "category": "Dal & Legumes",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 40,
      "katori": 130,
      "tbsp": 15
    },
    "kcal": 331,
    "p": 21.7,
    "c": 55.2,
    "f": 1.6,
    "fib": 9.1,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "dry toor dal",
      "arhar dal raw",
      "red gram dal",
      "thuvaram paruppu",
      "dal"
    ]
  },
  {
    "id": "food-toor-dal-cooked",
    "name": "Toor / Arhar Dal (Plain Boiled)",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "cup": 200,
      "serving": 180
    },
    "kcal": 107,
    "p": 7.0,
    "c": 17.8,
    "f": 0.5,
    "fib": 2.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "dal",
      "daal",
      "lentil",
      "yellow dal",
      "paruppu",
      "toor dal"
    ]
  },
  {
    "id": "food-moong-dal-dry",
    "name": "Moong Dal (Dry, Split Yellow)",
    "category": "Dal & Legumes",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 40,
      "katori": 130,
      "tbsp": 15
    },
    "kcal": 326,
    "p": 23.9,
    "c": 52.6,
    "f": 1.4,
    "fib": 9.4,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "dry moong dal",
      "green gram dal raw",
      "pasi paruppu",
      "dal"
    ]
  },
  {
    "id": "food-moong-dal-cooked",
    "name": "Moong Dal (Plain Boiled)",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "cup": 200,
      "serving": 180
    },
    "kcal": 105,
    "p": 7.7,
    "c": 17.0,
    "f": 0.5,
    "fib": 3.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "dal",
      "mung dal",
      "pasi paruppu",
      "moong dal"
    ]
  },
  {
    "id": "food-dal-tadka",
    "name": "Dal Tadka / Fry",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "serving": 190
    },
    "kcal": 126,
    "p": 5.7,
    "c": 15.1,
    "f": 4.5,
    "fib": 2.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "dal fry",
      "tadka dal",
      "dal"
    ]
  },
  {
    "id": "food-sambar",
    "name": "Sambar (South Indian Lentil Stew)",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "cup": 220,
      "serving": 180
    },
    "kcal": 70,
    "p": 3.5,
    "c": 10.4,
    "f": 1.4,
    "fib": 2.3,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "sambhar",
      "sambar",
      "dal"
    ]
  },
  {
    "id": "food-rajma-curry",
    "name": "Rajma Curry (Kidney Beans)",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 160,
      "serving": 200
    },
    "kcal": 113,
    "p": 5.4,
    "c": 14.2,
    "f": 3.6,
    "fib": 4.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "rajma masala",
      "kidney beans",
      "rajma"
    ]
  },
  {
    "id": "food-chole-curry",
    "name": "Chole / Chickpea Masala",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 160,
      "serving": 200
    },
    "kcal": 133,
    "p": 5.5,
    "c": 14.6,
    "f": 5.1,
    "fib": 3.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chana masala",
      "kabuli chana",
      "chole"
    ]
  },
  {
    "id": "food-kala-chana-boiled",
    "name": "Boiled Black Chana (Kala Chana)",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 160
    },
    "kcal": 125,
    "p": 8.2,
    "c": 17.2,
    "f": 2.2,
    "fib": 11.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "bengal gram",
      "black chana",
      "konda kadalai",
      "chana"
    ]
  },
  {
    "id": "food-moong-sprouts",
    "name": "Moong Sprouts (Short Indian Sprouts)",
    "category": "Dal & Legumes",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 90,
      "cup": 120
    },
    "kcal": 82,
    "p": 6.2,
    "c": 12.8,
    "f": 0.3,
    "fib": 4.7,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "sprouts",
      "ankurit moong",
      "pacha payaru",
      "moong"
    ]
  },
  {
    "id": "food-soya-chunks-dry",
    "name": "Soya Chunks / Granules (Dry Weight)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 50,
      "cup": 45,
      "katori": 30
    },
    "kcal": 345,
    "p": 52.0,
    "c": 33.0,
    "f": 0.5,
    "fib": 13.0,
    "dataType": "manufacturerLabel",
    "sourceName": "Nutrela / Soy TVP Manufacturer Label",
    "aliases": [
      "soyabean",
      "nutrela",
      "tvp",
      "soya chunks",
      "soya"
    ]
  },
  {
    "id": "food-soya-chunks-boiled",
    "name": "Soya Chunks (Boiled & Squeezed)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 100,
      "serving": 150
    },
    "kcal": 115,
    "p": 17.3,
    "c": 11.0,
    "f": 0.2,
    "fib": 4.3,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "soyabean",
      "boiled soya",
      "soya"
    ]
  },
  {
    "id": "food-whole-egg-raw",
    "name": "Whole Egg (Raw)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 50,
      "serving": 100
    },
    "kcal": 143,
    "p": 12.6,
    "c": 0.7,
    "f": 9.5,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "raw egg",
      "anda",
      "muttai",
      "egg"
    ]
  },
  {
    "id": "food-boiled-egg",
    "name": "Whole Egg (Boiled)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 50,
      "serving": 100
    },
    "kcal": 155,
    "p": 12.6,
    "c": 1.1,
    "f": 10.6,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "egg",
      "anda",
      "muttai",
      "boiled eggs"
    ]
  },
  {
    "id": "food-egg-white",
    "name": "Egg White (Raw / Boiled)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 33,
      "serving": 100
    },
    "kcal": 52,
    "p": 10.9,
    "c": 0.7,
    "f": 0.2,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "egg whites",
      "anda",
      "egg"
    ]
  },
  {
    "id": "food-egg-omelette",
    "name": "Egg Omelette / Bhurji (2 Eggs)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 125,
      "piece": 62
    },
    "kcal": 167,
    "p": 10.4,
    "c": 2.4,
    "f": 12.5,
    "fib": 0.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "omelet",
      "bhurji",
      "eggs",
      "egg"
    ]
  },
  {
    "id": "food-chicken-breast-raw",
    "name": "Chicken Breast (Raw, Boneless, Skinless)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "piece": 140
    },
    "kcal": 120,
    "p": 22.5,
    "c": 0.0,
    "f": 2.6,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "raw chicken breast",
      "boneless chicken",
      "chicken"
    ]
  },
  {
    "id": "food-chicken-breast-cooked",
    "name": "Chicken Breast (Cooked / Grilled, Skinless)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "piece": 120
    },
    "kcal": 165,
    "p": 31.0,
    "c": 0.0,
    "f": 3.6,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "chicken",
      "murgh",
      "grilled chicken",
      "chicken breast"
    ]
  },
  {
    "id": "food-chicken-thigh-cooked",
    "name": "Chicken Thigh (Cooked, Boneless, Skinless)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "piece": 75
    },
    "kcal": 179,
    "p": 24.8,
    "c": 0.0,
    "f": 8.2,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "chicken thigh",
      "dark meat chicken",
      "chicken"
    ]
  },
  {
    "id": "food-chicken-with-skin-cooked",
    "name": "Chicken with Skin (Cooked / Roasted)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "piece": 100
    },
    "kcal": 239,
    "p": 27.3,
    "c": 0.0,
    "f": 13.6,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "roast chicken",
      "chicken with skin",
      "chicken"
    ]
  },
  {
    "id": "food-chicken-curry",
    "name": "Chicken Curry (Homestyle)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 170,
      "serving": 220
    },
    "kcal": 150,
    "p": 15.0,
    "c": 2.5,
    "f": 8.9,
    "fib": 0.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chicken masala",
      "kozhi curry",
      "chicken"
    ]
  },
  {
    "id": "food-tandoori-chicken",
    "name": "Tandoori Chicken (Skinless Roasted)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 160,
      "piece": 85
    },
    "kcal": 206,
    "p": 26.0,
    "c": 0.8,
    "f": 11.0,
    "fib": 0.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chicken tikka",
      "tandoori",
      "chicken"
    ]
  },
  {
    "id": "food-rohu-raw",
    "name": "Rohu Fish (Raw Edible Portion)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "piece": 100
    },
    "kcal": 102,
    "p": 19.7,
    "c": 0.0,
    "f": 2.4,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "rohu",
      "rui",
      "freshwater fish",
      "macchi",
      "fish"
    ]
  },
  {
    "id": "food-rohu-cooked",
    "name": "Rohu Fish (Pan-Seared / Grilled)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 120,
      "piece": 85
    },
    "kcal": 165,
    "p": 25.3,
    "c": 0.0,
    "f": 6.9,
    "fib": 0.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "rohu",
      "fried rohu",
      "grilled fish",
      "macchi",
      "fish"
    ]
  },
  {
    "id": "food-salmon-raw",
    "name": "Atlantic Salmon (Raw, Farmed)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "piece": 100
    },
    "kcal": 208,
    "p": 20.4,
    "c": 0.0,
    "f": 13.4,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "raw salmon",
      "salmon sashimi",
      "fish"
    ]
  },
  {
    "id": "food-salmon-cooked",
    "name": "Atlantic Salmon (Cooked / Grilled)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 130,
      "piece": 100
    },
    "kcal": 206,
    "p": 22.1,
    "c": 0.0,
    "f": 12.4,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "salmon",
      "grilled salmon",
      "fish"
    ]
  },
  {
    "id": "food-tofu-firm",
    "name": "Firm Tofu (Soy Paneer)",
    "category": "Eggs, Meat & Soya",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 100,
      "katori": 100
    },
    "kcal": 144,
    "p": 17.3,
    "c": 2.8,
    "f": 8.7,
    "fib": 2.3,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "soya paneer",
      "tofu"
    ]
  },
  {
    "id": "food-paneer-raw",
    "name": "Paneer (Fresh Cottage Cheese, Regular)",
    "category": "Dairy & Protein",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 100,
      "katori": 100
    },
    "kcal": 305,
    "p": 18.9,
    "c": 2.4,
    "f": 24.8,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "cottage cheese",
      "paneer",
      "malai paneer"
    ]
  },
  {
    "id": "food-paneer-bhurji",
    "name": "Paneer Bhurji",
    "category": "Dairy & Protein",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 140,
      "serving": 180
    },
    "kcal": 241,
    "p": 12.7,
    "c": 4.3,
    "f": 19.4,
    "fib": 1.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "paneer",
      "scrambled paneer"
    ]
  },
  {
    "id": "food-palak-paneer",
    "name": "Palak Paneer",
    "category": "Dairy & Protein",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 160,
      "serving": 200
    },
    "kcal": 152,
    "p": 8.0,
    "c": 3.5,
    "f": 11.7,
    "fib": 1.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "spinach paneer",
      "paneer"
    ]
  },
  {
    "id": "food-milk-toned",
    "name": "Toned Milk (Packaged 3% Fat)",
    "category": "Dairy & Protein",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 240,
      "serving": 250
    },
    "kcal": 58,
    "p": 3.0,
    "c": 4.7,
    "f": 3.0,
    "fib": 0.0,
    "dataType": "manufacturerLabel",
    "sourceName": "Amul Taaza Toned Milk Label",
    "aliases": [
      "milk",
      "doodh",
      "paal",
      "amul taaza",
      "toned milk"
    ]
  },
  {
    "id": "food-milk-whole",
    "name": "Full Cream Milk (6% Fat)",
    "category": "Dairy & Protein",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 240,
      "serving": 250
    },
    "kcal": 87,
    "p": 3.2,
    "c": 5.0,
    "f": 6.0,
    "fib": 0.0,
    "dataType": "manufacturerLabel",
    "sourceName": "Amul Gold Full Cream Milk Label",
    "aliases": [
      "buffalo milk",
      "doodh",
      "paal",
      "amul gold",
      "milk"
    ]
  },
  {
    "id": "food-curd-dahi",
    "name": "Curd / Dahi (Plain Whole Milk Yogurt)",
    "category": "Dairy & Protein",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "cup": 200,
      "tbsp": 15
    },
    "kcal": 62,
    "p": 3.5,
    "c": 4.4,
    "f": 3.3,
    "fib": 0.0,
    "dataType": "manufacturerLabel",
    "sourceName": "Amul Masti Dahi / Whole Milk Curd",
    "aliases": [
      "yogurt",
      "dahi",
      "thayir",
      "curd"
    ]
  },
  {
    "id": "food-buttermilk-chaas",
    "name": "Plain Buttermilk / Chaas (Mor)",
    "category": "Dairy & Protein",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 250,
      "serving": 250
    },
    "kcal": 25,
    "p": 1.4,
    "c": 1.8,
    "f": 1.3,
    "fib": 0.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "mattha",
      "mor",
      "chaas",
      "buttermilk"
    ]
  },
  {
    "id": "food-whey-protein",
    "name": "Whey Protein Concentrate / Isolate",
    "category": "Dairy & Protein",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 31,
      "tbsp": 10
    },
    "kcal": 390,
    "p": 79.0,
    "c": 9.9,
    "f": 3.8,
    "fib": 1.6,
    "dataType": "manufacturerLabel",
    "sourceName": "ON Gold Standard Whey Blend Label",
    "aliases": [
      "protein scoop",
      "whey",
      "protein powder"
    ]
  },
  {
    "id": "food-mixed-veg-sabzi",
    "name": "Mixed Vegetable Sabzi",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 120,
      "serving": 160
    },
    "kcal": 77,
    "p": 1.6,
    "c": 6.9,
    "f": 4.6,
    "fib": 3.3,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "sabji",
      "vegetables",
      "veg curry"
    ]
  },
  {
    "id": "food-bhindi-sabzi",
    "name": "Bhindi Masala / Okra Sabzi",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "serving": 150
    },
    "kcal": 88,
    "p": 2.4,
    "c": 5.9,
    "f": 5.9,
    "fib": 4.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "ladyfinger",
      "okra",
      "vendakkai fry",
      "sabzi"
    ]
  },
  {
    "id": "food-boiled-potato",
    "name": "Potato (Boiled, Peeled / Aloo)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 125,
      "katori": 135
    },
    "kcal": 86,
    "p": 1.7,
    "c": 20.1,
    "f": 0.1,
    "fib": 1.9,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "aloo",
      "potatoes",
      "urulaikizhangu",
      "boiled potato"
    ]
  },
  {
    "id": "food-sweet-potato-boiled",
    "name": "Sweet Potato (Boiled, Peeled)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 125,
      "serving": 150
    },
    "kcal": 76,
    "p": 1.4,
    "c": 17.7,
    "f": 0.1,
    "fib": 3.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "shakarkandi",
      "sakkaraivalli kizhangu",
      "sweet potato"
    ]
  },
  {
    "id": "food-kachumber-salad",
    "name": "Cucumber Tomato Onion Salad (Fresh)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 100,
      "serving": 150
    },
    "kcal": 24,
    "p": 0.9,
    "c": 4.6,
    "f": 0.3,
    "fib": 1.4,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "salad",
      "kachumber",
      "vegetables"
    ]
  },
  {
    "id": "food-steamed-broccoli",
    "name": "Broccoli (Boiled / Steamed)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 85,
      "cup": 155
    },
    "kcal": 35,
    "p": 2.4,
    "c": 7.2,
    "f": 0.4,
    "fib": 3.3,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "broccoli",
      "vegetables",
      "greens"
    ]
  },
  {
    "id": "food-drumstick-raw",
    "name": "Drumstick Pods (Murungakkai, Raw Edible)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 40,
      "katori": 85
    },
    "kcal": 29,
    "p": 2.6,
    "c": 3.8,
    "f": 0.1,
    "fib": 6.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "murungakkai",
      "moringa pods",
      "saijan",
      "vegetables"
    ]
  },
  {
    "id": "food-brinjal-eggplant",
    "name": "Brinjal / Eggplant (Kathirikai, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 90,
      "piece": 110
    },
    "kcal": 25,
    "p": 1.5,
    "c": 4.0,
    "f": 0.3,
    "fib": 4.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "kathirikai",
      "baingan",
      "eggplant",
      "vegetables"
    ]
  },
  {
    "id": "food-bitter-gourd",
    "name": "Bitter Gourd (Pavakkai / Karela, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 90,
      "piece": 85
    },
    "kcal": 21,
    "p": 1.4,
    "c": 2.8,
    "f": 0.2,
    "fib": 3.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "pavakkai",
      "karela",
      "vegetables"
    ]
  },
  {
    "id": "food-bottle-gourd",
    "name": "Bottle Gourd (Sorakkai / Lauki, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 140
    },
    "kcal": 11,
    "p": 0.5,
    "c": 1.7,
    "f": 0.1,
    "fib": 2.1,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "sorakkai",
      "lauki",
      "dudhi",
      "vegetables"
    ]
  },
  {
    "id": "food-ridge-gourd",
    "name": "Ridge Gourd (Peerkangai / Turai, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 110,
      "cup": 135
    },
    "kcal": 13,
    "p": 0.9,
    "c": 1.7,
    "f": 0.1,
    "fib": 1.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "peerkangai",
      "turai",
      "vegetables"
    ]
  },
  {
    "id": "food-snake-gourd",
    "name": "Snake Gourd (Pudalangai, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 110,
      "cup": 135
    },
    "kcal": 12,
    "p": 0.6,
    "c": 1.6,
    "f": 0.3,
    "fib": 2.3,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "pudalangai",
      "chichinda",
      "vegetables"
    ]
  },
  {
    "id": "food-ash-gourd",
    "name": "Ash Gourd (Vellai Poosanikai, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 140
    },
    "kcal": 17,
    "p": 0.8,
    "c": 2.8,
    "f": 0.1,
    "fib": 3.4,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "poosanikai",
      "petha",
      "winter melon",
      "vegetables"
    ]
  },
  {
    "id": "food-pumpkin",
    "name": "Yellow Pumpkin (Parangikkai / Kaddu, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 140
    },
    "kcal": 23,
    "p": 0.8,
    "c": 4.0,
    "f": 0.2,
    "fib": 2.6,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "parangikkai",
      "kaddu",
      "vegetables"
    ]
  },
  {
    "id": "food-carrot",
    "name": "Carrot (Orange / Red, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 65,
      "katori": 95
    },
    "kcal": 33,
    "p": 0.9,
    "c": 5.5,
    "f": 0.5,
    "fib": 4.2,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "gajar",
      "carrot",
      "vegetables"
    ]
  },
  {
    "id": "food-beetroot",
    "name": "Beetroot (Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 85,
      "katori": 100
    },
    "kcal": 36,
    "p": 1.9,
    "c": 6.2,
    "f": 0.1,
    "fib": 3.3,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "chukandar",
      "beet",
      "beetroot",
      "vegetables"
    ]
  },
  {
    "id": "food-green-beans",
    "name": "Green Beans / French Beans (Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 90,
      "cup": 110
    },
    "kcal": 24,
    "p": 2.5,
    "c": 2.7,
    "f": 0.3,
    "fib": 4.4,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "beans",
      "french beans",
      "vegetables"
    ]
  },
  {
    "id": "food-cabbage",
    "name": "Cabbage (Muttaikose, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 75,
      "cup": 90
    },
    "kcal": 22,
    "p": 1.4,
    "c": 3.2,
    "f": 0.1,
    "fib": 2.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "muttaikose",
      "patta gobhi",
      "cabbage",
      "vegetables"
    ]
  },
  {
    "id": "food-cauliflower",
    "name": "Cauliflower (Gobi, Raw Florets)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 85,
      "cup": 105
    },
    "kcal": 23,
    "p": 2.1,
    "c": 2.0,
    "f": 0.4,
    "fib": 3.7,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "gobi",
      "phool gobhi",
      "cauliflower",
      "vegetables"
    ]
  },
  {
    "id": "food-spinach",
    "name": "Spinach / Keerai Leaves (Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 50,
      "cup": 60,
      "serving": 100
    },
    "kcal": 24,
    "p": 2.1,
    "c": 2.0,
    "f": 0.6,
    "fib": 2.4,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "keerai",
      "palak",
      "murungai keerai",
      "araikeerai",
      "greens"
    ]
  },
  {
    "id": "food-tomato",
    "name": "Tomato (Thakkali, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 85,
      "katori": 100
    },
    "kcal": 20,
    "p": 0.9,
    "c": 2.7,
    "f": 0.5,
    "fib": 1.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "thakkali",
      "tamatar",
      "tomato",
      "vegetables"
    ]
  },
  {
    "id": "food-onion",
    "name": "Onion (Vengayam, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 80,
      "katori": 95
    },
    "kcal": 48,
    "p": 1.5,
    "c": 9.6,
    "f": 0.2,
    "fib": 2.5,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "vengayam",
      "pyaz",
      "onion",
      "vegetables"
    ]
  },
  {
    "id": "food-cucumber",
    "name": "Cucumber (Vellarikkai, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 140,
      "katori": 95
    },
    "kcal": 15,
    "p": 0.7,
    "c": 3.6,
    "f": 0.1,
    "fib": 0.5,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "vellarikkai",
      "kheera",
      "salad",
      "vegetables"
    ]
  },
  {
    "id": "food-capsicum",
    "name": "Capsicum / Bell Pepper (Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 100,
      "katori": 85
    },
    "kcal": 22,
    "p": 1.3,
    "c": 3.5,
    "f": 0.2,
    "fib": 2.1,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "kudaimilagai",
      "shimla mirch",
      "capsicum",
      "vegetables"
    ]
  },
  {
    "id": "food-green-peas",
    "name": "Green Peas (Pachai Pattani, Fresh)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 95,
      "cup": 145
    },
    "kcal": 94,
    "p": 7.2,
    "c": 15.9,
    "f": 0.1,
    "fib": 4.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "pattani",
      "matar",
      "peas",
      "vegetables"
    ]
  },
  {
    "id": "food-mushroom",
    "name": "Mushrooms (Button / Kalan, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 65,
      "serving": 100
    },
    "kcal": 22,
    "p": 3.1,
    "c": 3.3,
    "f": 0.3,
    "fib": 1.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "kalan",
      "mushroom",
      "vegetables"
    ]
  },
  {
    "id": "food-sweet-corn",
    "name": "Sweet Corn (Boiled / Steamed Kernels)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 155
    },
    "kcal": 96,
    "p": 3.4,
    "c": 21.0,
    "f": 1.5,
    "fib": 2.4,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "cholam",
      "makka",
      "corn",
      "vegetables"
    ]
  },
  {
    "id": "food-elephant-yam",
    "name": "Elephant Foot Yam (Senai Kizhangu, Raw)",
    "category": "Vegetables & Salad",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "serving": 140
    },
    "kcal": 84,
    "p": 2.6,
    "c": 17.5,
    "f": 0.1,
    "fib": 4.2,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "senai kizhangu",
      "karunai kizhangu",
      "suran",
      "vegetables"
    ]
  },
  {
    "id": "food-banana",
    "name": "Banana (Robusta / Cavendish, Peeled)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 105,
      "serving": 105
    },
    "kcal": 105,
    "p": 1.2,
    "c": 23.6,
    "f": 0.3,
    "fib": 2.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "kela",
      "vazhaipazham",
      "banana",
      "fruit"
    ]
  },
  {
    "id": "food-red-banana",
    "name": "Red / Small Banana (Sevvazhai / Yelakki, Peeled)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 65,
      "serving": 65
    },
    "kcal": 112,
    "p": 1.3,
    "c": 25.2,
    "f": 0.3,
    "fib": 2.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "sevvazhai",
      "yelakki",
      "poovan",
      "vazhaipazham",
      "banana",
      "fruit"
    ]
  },
  {
    "id": "food-apple",
    "name": "Apple (Seb, With Skin, Core-Free)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 145,
      "serving": 145
    },
    "kcal": 62,
    "p": 0.3,
    "c": 13.1,
    "f": 0.6,
    "fib": 2.6,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "seb",
      "apple",
      "fruit"
    ]
  },
  {
    "id": "food-papaya",
    "name": "Papaya (Papita, Ripe Edible Cubes)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 145
    },
    "kcal": 24,
    "p": 0.4,
    "c": 4.6,
    "f": 0.1,
    "fib": 2.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "papita",
      "pappali",
      "papaya",
      "fruit"
    ]
  },
  {
    "id": "food-orange",
    "name": "Orange (Santra / Kamala, Peeled Pulp)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 100,
      "serving": 100
    },
    "kcal": 37,
    "p": 0.7,
    "c": 7.9,
    "f": 0.1,
    "fib": 1.3,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "santra",
      "kamala pazham",
      "orange",
      "mandarin",
      "fruit"
    ]
  },
  {
    "id": "food-sweet-lime-mosambi",
    "name": "Sweet Lime (Mosambi / Saathukudi, Pulp)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 110,
      "serving": 110
    },
    "kcal": 27,
    "p": 0.8,
    "c": 5.2,
    "f": 0.2,
    "fib": 2.1,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "mosambi",
      "mousambi",
      "saathukudi",
      "sweet lime",
      "fruit"
    ]
  },
  {
    "id": "food-guava",
    "name": "Guava (Amrood / Koyya, White Flesh)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 100,
      "serving": 100
    },
    "kcal": 32,
    "p": 1.4,
    "c": 5.1,
    "f": 0.3,
    "fib": 8.6,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "amrood",
      "peru",
      "koyya",
      "guava",
      "fruit"
    ]
  },
  {
    "id": "food-pomegranate",
    "name": "Pomegranate Seeds / Arils (Anar)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 100,
      "cup": 150
    },
    "kcal": 55,
    "p": 1.3,
    "c": 11.6,
    "f": 0.2,
    "fib": 2.8,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "anaar",
      "madhulai",
      "pomegranate",
      "fruit"
    ]
  },
  {
    "id": "food-mango",
    "name": "Mango (Aam / Mambazham, Ripe Pulp)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 125,
      "piece": 165
    },
    "kcal": 50,
    "p": 0.5,
    "c": 10.3,
    "f": 0.5,
    "fib": 1.7,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "aam",
      "mambazham",
      "mango",
      "fruit"
    ]
  },
  {
    "id": "food-watermelon",
    "name": "Watermelon (Tharpoosani, Red Flesh)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 150,
      "serving": 200
    },
    "kcal": 20,
    "p": 0.6,
    "c": 3.9,
    "f": 0.2,
    "fib": 0.7,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "tharpoosani",
      "tarbooz",
      "watermelon",
      "fruit"
    ]
  },
  {
    "id": "food-muskmelon",
    "name": "Muskmelon / Cantaloupe (Kirni, Flesh)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 155
    },
    "kcal": 28,
    "p": 0.5,
    "c": 5.4,
    "f": 0.2,
    "fib": 1.5,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "kirni",
      "kharbuja",
      "cantaloupe",
      "muskmelon",
      "fruit"
    ]
  },
  {
    "id": "food-pineapple",
    "name": "Pineapple (Annasi Pazham, Edible)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "slice": 85,
      "cup": 165
    },
    "kcal": 43,
    "p": 0.5,
    "c": 9.4,
    "f": 0.2,
    "fib": 3.5,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "annasi",
      "ananas",
      "pineapple",
      "fruit"
    ]
  },
  {
    "id": "food-grapes",
    "name": "Grapes (Drakshai, Seeded / Table)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 110,
      "cup": 150
    },
    "kcal": 61,
    "p": 0.8,
    "c": 13.2,
    "f": 0.3,
    "fib": 1.4,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "drakshai",
      "angoor",
      "panneer drakshai",
      "grapes",
      "fruit"
    ]
  },
  {
    "id": "food-sapota-chikoo",
    "name": "Sapota / Chikoo (Sappotta, Peeled)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 65,
      "serving": 130
    },
    "kcal": 73,
    "p": 0.9,
    "c": 13.9,
    "f": 1.3,
    "fib": 9.6,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "sappotta",
      "chikoo",
      "sapota",
      "fruit"
    ]
  },
  {
    "id": "food-jackfruit-ripe",
    "name": "Jackfruit Ripe (Palapazham, Bulbs)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "piece": 22,
      "katori": 120
    },
    "kcal": 72,
    "p": 2.7,
    "c": 14.0,
    "f": 0.1,
    "fib": 3.6,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "palapazham",
      "kathal",
      "jackfruit",
      "fruit"
    ]
  },
  {
    "id": "food-custard-apple",
    "name": "Custard Apple (Seethapazham, Edible Pulp)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 90,
      "serving": 90
    },
    "kcal": 99,
    "p": 1.6,
    "c": 20.4,
    "f": 0.4,
    "fib": 5.1,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "seethapazham",
      "sitaphal",
      "custard apple",
      "fruit"
    ]
  },
  {
    "id": "food-dates-dry",
    "name": "Dates (Perichambazham / Khajoor, Pitted)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 8,
      "serving": 24
    },
    "kcal": 311,
    "p": 2.4,
    "c": 72.7,
    "f": 0.4,
    "fib": 9.1,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "perichambazham",
      "khajoor",
      "dates",
      "fruit"
    ]
  },
  {
    "id": "food-kiwi",
    "name": "Kiwi Fruit (Peeled Flesh)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 70,
      "serving": 140
    },
    "kcal": 61,
    "p": 1.1,
    "c": 14.7,
    "f": 0.5,
    "fib": 3.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "kiwi",
      "fruit"
    ]
  },
  {
    "id": "food-pear",
    "name": "Pear (Berikkai / Nashpati)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 155,
      "serving": 155
    },
    "kcal": 57,
    "p": 0.4,
    "c": 15.2,
    "f": 0.1,
    "fib": 3.1,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "berikkai",
      "nashpati",
      "pear",
      "fruit"
    ]
  },
  {
    "id": "food-tender-coconut-water",
    "name": "Tender Coconut Water (Ilaneer)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 240,
      "serving": 300
    },
    "kcal": 15,
    "p": 0.3,
    "c": 3.2,
    "f": 0.2,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "ilaneer",
      "nariyal pani",
      "coconut water"
    ]
  },
  {
    "id": "food-nungu-ice-apple",
    "name": "Nungu / Ice Apple (Palm Fruit)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 30,
      "serving": 120
    },
    "kcal": 24,
    "p": 0.5,
    "c": 4.9,
    "f": 0.1,
    "fib": 2.4,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 (ICMR-NIN)",
    "aliases": [
      "nungu",
      "tadgola",
      "ice apple",
      "fruit"
    ]
  },
  {
    "id": "food-almonds",
    "name": "Almonds (Badam, Raw)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 1.2,
      "tbsp": 9,
      "serving": 28
    },
    "kcal": 579,
    "p": 21.2,
    "c": 21.6,
    "f": 49.9,
    "fib": 12.5,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "badam",
      "almonds",
      "nuts"
    ]
  },
  {
    "id": "food-roasted-peanuts",
    "name": "Roasted Peanuts (Moongphali / Verkadalai)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 30,
      "tbsp": 10
    },
    "kcal": 587,
    "p": 24.4,
    "c": 21.3,
    "f": 49.7,
    "fib": 8.4,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "singdana",
      "groundnut",
      "verkadalai",
      "peanuts"
    ]
  },
  {
    "id": "food-peanut-butter",
    "name": "Unsweetened Peanut Butter (Natural)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "tbsp",
    "gramsPerUnit": {
      "tbsp": 16,
      "tsp": 5.3,
      "serving": 32
    },
    "kcal": 639,
    "p": 30.0,
    "c": 18.0,
    "f": 49.0,
    "fib": 9.0,
    "dataType": "manufacturerLabel",
    "sourceName": "Pintola All Natural Unsweetened PB Label",
    "aliases": [
      "pb",
      "peanut butter"
    ]
  },
  {
    "id": "food-cow-ghee",
    "name": "Desi Ghee / Clarified Butter",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "tsp",
    "gramsPerUnit": {
      "tsp": 5,
      "tbsp": 14
    },
    "kcal": 900,
    "p": 0.0,
    "c": 0.0,
    "f": 100.0,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "IFCT 2017 / FSSAI Milk Fat Standard",
    "aliases": [
      "ghee",
      "clarified butter",
      "nei"
    ]
  },
  {
    "id": "food-cooking-oil",
    "name": "Cooking Oil (Groundnut / Sunflower / Olive)",
    "category": "Fruits, Nuts & Fats",
    "defaultUnit": "tsp",
    "gramsPerUnit": {
      "tsp": 4.5,
      "tbsp": 13.5
    },
    "kcal": 884,
    "p": 0.0,
    "c": 0.0,
    "f": 100.0,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "tel",
      "oil",
      "ennai"
    ]
  },
  {
    "id": "food-masala-chai",
    "name": "Indian Milk Tea (Chai With Sugar)",
    "category": "Tea & Snacks",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 150,
      "serving": 150
    },
    "kcal": 53,
    "p": 1.8,
    "c": 7.5,
    "f": 1.8,
    "fib": 0.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "tea",
      "chai"
    ]
  },
  {
    "id": "food-black-coffee",
    "name": "Black Coffee (Unsweetened)",
    "category": "Tea & Snacks",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 200,
      "serving": 200
    },
    "kcal": 1,
    "p": 0.1,
    "c": 0.0,
    "f": 0.0,
    "fib": 0.0,
    "dataType": "verifiedReference",
    "sourceName": "USDA FoodData Central",
    "aliases": [
      "coffee",
      "black coffee"
    ]
  },
  {
    "id": "food-roasted-makhana",
    "name": "Dry Roasted Makhana (Fox Nuts)",
    "category": "Tea & Snacks",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 12,
      "serving": 25
    },
    "kcal": 350,
    "p": 9.7,
    "c": 76.9,
    "f": 0.4,
    "fib": 7.5,
    "dataType": "verifiedReference",
    "sourceName": "NIN Indian Food Composition Benchmark",
    "aliases": [
      "foxnuts",
      "lotus seeds",
      "makhana"
    ]
  },
  {
    "id": "food-ven-pongal",
    "name": "Ven Pongal (Khara / Ghee Pongal)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 165,
      "cup": 200,
      "serving": 220
    },
    "kcal": 133,
    "p": 3.9,
    "c": 19.3,
    "f": 4.2,
    "fib": 1.4,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "pongal",
      "khara pongal",
      "ven pongal",
      "tamil"
    ]
  },
  {
    "id": "food-sakkarai-pongal",
    "name": "Sakkarai Pongal (Sweet Jaggery Pongal)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "serving": 180
    },
    "kcal": 213,
    "p": 3.7,
    "c": 37.8,
    "f": 4.9,
    "fib": 1.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "sweet pongal",
      "chakkarai pongal",
      "sakkarai pongal",
      "tamil"
    ]
  },
  {
    "id": "food-rava-dosa",
    "name": "Rava Dosa (Crispy Semolina)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 95,
      "serving": 190
    },
    "kcal": 211,
    "p": 5.2,
    "c": 36.1,
    "f": 4.8,
    "fib": 3.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "dosa",
      "ravai dosai",
      "rava dosa",
      "tamil"
    ]
  },
  {
    "id": "food-adai-dosa",
    "name": "Adai Dosa (Multi-Lentil Protein Dosa)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 100,
      "serving": 200
    },
    "kcal": 196,
    "p": 8.2,
    "c": 30.4,
    "f": 4.3,
    "fib": 4.3,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "adai",
      "adai dosai",
      "dosa",
      "tamil"
    ]
  },
  {
    "id": "food-kal-dosa",
    "name": "Kal Dosa / Set Dosa (Soft)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 85,
      "serving": 170
    },
    "kcal": 169,
    "p": 4.9,
    "c": 30.1,
    "f": 3.0,
    "fib": 2.4,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kal dosai",
      "set dosa",
      "dosa",
      "tamil"
    ]
  },
  {
    "id": "food-pesarattu",
    "name": "Pesarattu / Pacha Payaru Dosa (Green Moong)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 95,
      "serving": 190
    },
    "kcal": 166,
    "p": 8.8,
    "c": 23.2,
    "f": 3.8,
    "fib": 6.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "moong dosa",
      "pacha payaru dosai",
      "dosa"
    ]
  },
  {
    "id": "food-appam",
    "name": "Appam (Hopper)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 65,
      "serving": 130
    },
    "kcal": 160,
    "p": 2.9,
    "c": 27.8,
    "f": 3.9,
    "fib": 1.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "aappam",
      "palappam",
      "appam",
      "tamil"
    ]
  },
  {
    "id": "food-idiyappam",
    "name": "Idiyappam (Steamed String Hoppers)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 50,
      "serving": 150
    },
    "kcal": 145,
    "p": 3.1,
    "c": 30.9,
    "f": 0.7,
    "fib": 1.1,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "nool puttu",
      "string hoppers",
      "idiyappam",
      "tamil"
    ]
  },
  {
    "id": "food-puttu",
    "name": "Puttu (Steamed Rice & Coconut)",
    "category": "Tamil & South Indian",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "katori": 130,
      "piece": 75
    },
    "kcal": 184,
    "p": 3.5,
    "c": 31.5,
    "f": 4.6,
    "fib": 2.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "arisi puttu",
      "puttu",
      "tamil",
      "kerala"
    ]
  },
  {
    "id": "food-ragi-puttu",
    "name": "Ragi Puttu (Finger Millet)",
    "category": "Tamil & South Indian",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 150,
      "katori": 130
    },
    "kcal": 172,
    "p": 3.3,
    "c": 27.4,
    "f": 5.2,
    "fib": 5.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kelvaragu puttu",
      "finger millet",
      "ragi puttu",
      "tamil"
    ]
  },
  {
    "id": "food-kuzhi-paniyaram",
    "name": "Kuzhi Paniyaram",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 25,
      "serving": 100
    },
    "kcal": 195,
    "p": 5.4,
    "c": 31.2,
    "f": 5.1,
    "fib": 2.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "paniyaram",
      "kara paniyaram",
      "paddu",
      "tamil"
    ]
  },
  {
    "id": "food-medu-vada",
    "name": "Medu Vada (Ulundhu Vadai)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 50,
      "serving": 100
    },
    "kcal": 243,
    "p": 9.8,
    "c": 22.2,
    "f": 12.4,
    "fib": 5.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "vada",
      "vadai",
      "ulundhu vadai",
      "medu vada",
      "tamil"
    ]
  },
  {
    "id": "food-masala-vada",
    "name": "Masala Vada (Paruppu Vadai)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 45,
      "serving": 90
    },
    "kcal": 269,
    "p": 10.3,
    "c": 23.5,
    "f": 14.6,
    "fib": 7.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "paruppu vadai",
      "vada",
      "masala vada",
      "tamil"
    ]
  },
  {
    "id": "food-parotta",
    "name": "Parotta (Madurai / Malabar Layered)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 95,
      "serving": 190
    },
    "kcal": 345,
    "p": 7.1,
    "c": 49.8,
    "f": 12.7,
    "fib": 1.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "porotta",
      "barotta",
      "parotta",
      "tamil"
    ]
  },
  {
    "id": "food-kothu-parotta",
    "name": "Chicken Kothu Parotta (With Egg)",
    "category": "Tamil & South Indian",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 300,
      "katori": 190
    },
    "kcal": 232,
    "p": 10.1,
    "c": 21.4,
    "f": 11.6,
    "fib": 1.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kothu porotta",
      "chicken kothu",
      "kothu parotta",
      "tamil"
    ]
  },
  {
    "id": "food-egg-kothu-parotta",
    "name": "Egg Kothu Parotta",
    "category": "Tamil & South Indian",
    "defaultUnit": "serving",
    "gramsPerUnit": {
      "serving": 280,
      "katori": 180
    },
    "kcal": 231,
    "p": 6.7,
    "c": 24.3,
    "f": 11.7,
    "fib": 1.4,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "egg kothu",
      "muttai kothu parotta",
      "kothu parotta",
      "tamil"
    ]
  },
  {
    "id": "food-rasam",
    "name": "Tomato Pepper Rasam",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "cup": 200,
      "serving": 180
    },
    "kcal": 19,
    "p": 0.5,
    "c": 2.7,
    "f": 0.6,
    "fib": 0.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "thakkali rasam",
      "milagu rasam",
      "rasam",
      "tamil"
    ]
  },
  {
    "id": "food-poriyal",
    "name": "Vegetable Poriyal (Stir-Fry With Coconut)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 100,
      "serving": 130
    },
    "kcal": 95,
    "p": 2.4,
    "c": 5.4,
    "f": 6.9,
    "fib": 5.1,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "beans poriyal",
      "cabbage poriyal",
      "carrot poriyal",
      "poriyal",
      "tamil"
    ]
  },
  {
    "id": "food-kootu",
    "name": "Vegetable Dal Kootu (Chow Chow / Pudalangai)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "serving": 180
    },
    "kcal": 94,
    "p": 4.2,
    "c": 9.3,
    "f": 4.3,
    "fib": 3.7,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kootu",
      "keerai kootu",
      "paruppu kootu",
      "tamil"
    ]
  },
  {
    "id": "food-avial",
    "name": "Avial (Mixed Veg Coconut-Curd Gravy)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 145,
      "serving": 180
    },
    "kcal": 109,
    "p": 2.4,
    "c": 4.5,
    "f": 8.9,
    "fib": 4.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "aviyal",
      "avial",
      "tamil"
    ]
  },
  {
    "id": "food-vatha-kulambu",
    "name": "Vatha Kulambu / Kara Kulambu",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 130,
      "tbsp": 15
    },
    "kcal": 63,
    "p": 0.6,
    "c": 5.9,
    "f": 4.1,
    "fib": 1.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "vatha kuzhambu",
      "kara kulambu",
      "kuzhambu",
      "tamil"
    ]
  },
  {
    "id": "food-meen-kulambu",
    "name": "Meen Kulambu (Tamil Fish Curry)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 160,
      "serving": 200
    },
    "kcal": 97,
    "p": 11.3,
    "c": 3.3,
    "f": 4.2,
    "fib": 0.7,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "meen kuzhambu",
      "fish curry",
      "meen kulambu",
      "tamil"
    ]
  },
  {
    "id": "food-chicken-chettinad",
    "name": "Chicken Chettinad Gravy (Kozhi Kulambu)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 160,
      "serving": 200
    },
    "kcal": 166,
    "p": 15.2,
    "c": 2.6,
    "f": 10.6,
    "fib": 1.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chettinad chicken",
      "kozhi kulambu",
      "kozhi kuzhambu",
      "chicken",
      "tamil"
    ]
  },
  {
    "id": "food-mutton-kulambu",
    "name": "Mutton Kulambu / Goat Curry",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 160,
      "serving": 200
    },
    "kcal": 168,
    "p": 12.9,
    "c": 2.2,
    "f": 12.0,
    "fib": 1.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "mutton kuzhambu",
      "goat curry",
      "mutton kulambu",
      "tamil"
    ]
  },
  {
    "id": "food-curd-rice",
    "name": "Curd Rice (Thayir Sadam)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 155,
      "serving": 220
    },
    "kcal": 106,
    "p": 3.1,
    "c": 16.3,
    "f": 3.0,
    "fib": 0.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "thayir sadam",
      "dahi chawal",
      "curd rice",
      "tamil"
    ]
  },
  {
    "id": "food-lemon-rice",
    "name": "Lemon Rice (Elumichai Sadam)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 145,
      "serving": 200
    },
    "kcal": 176,
    "p": 3.9,
    "c": 25.2,
    "f": 6.6,
    "fib": 1.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chitranna",
      "elumichai sadam",
      "lemon rice",
      "tamil"
    ]
  },
  {
    "id": "food-puliyodharai",
    "name": "Puliyodharai (Tamarind Rice)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "serving": 210
    },
    "kcal": 171,
    "p": 3.6,
    "c": 26.7,
    "f": 5.6,
    "fib": 1.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "puliyogare",
      "tamarind rice",
      "puli sadam",
      "puliyodharai",
      "tamil"
    ]
  },
  {
    "id": "food-tomato-rice",
    "name": "Thakkali Sadam (Tomato Rice)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 155,
      "serving": 215
    },
    "kcal": 126,
    "p": 2.5,
    "c": 21.2,
    "f": 3.3,
    "fib": 1.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "tomato rice",
      "thakkali",
      "thakkali sadam",
      "tamil"
    ]
  },
  {
    "id": "food-sambar-sadam",
    "name": "Sambar Sadam / Bisi Bele Bath",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 180,
      "serving": 240
    },
    "kcal": 117,
    "p": 3.5,
    "c": 19.2,
    "f": 2.7,
    "fib": 2.2,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "sambar rice",
      "bisi bele bath",
      "sambar sadam",
      "tamil"
    ]
  },
  {
    "id": "food-ragi-kali",
    "name": "Ragi Kali / Ragi Mudde (Finger Millet)",
    "category": "Tamil & South Indian",
    "defaultUnit": "piece",
    "gramsPerUnit": {
      "piece": 150,
      "serving": 200
    },
    "kcal": 113,
    "p": 2.5,
    "c": 23.4,
    "f": 0.7,
    "fib": 3.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "ragi koozh",
      "kelvaragu kali",
      "ragi mudde",
      "tamil"
    ]
  },
  {
    "id": "food-millet-rice",
    "name": "Cooked Foxtail / Little Millet (Thinai / Samai)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 125,
      "serving": 175
    },
    "kcal": 116,
    "p": 4.3,
    "c": 21.4,
    "f": 1.5,
    "fib": 2.8,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "thinai",
      "kambu",
      "samai",
      "varagu",
      "foxtail millet",
      "tamil"
    ]
  },
  {
    "id": "food-sundal",
    "name": "Kondakadalai / Black Chana Sundal",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 115,
      "cup": 150
    },
    "kcal": 160,
    "p": 7.9,
    "c": 16.5,
    "f": 6.7,
    "fib": 10.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "chana sundal",
      "beach sundal",
      "moong sundal",
      "sundal",
      "tamil"
    ]
  },
  {
    "id": "food-kadala-curry",
    "name": "Kadala Curry (Black Chickpea Coconut Gravy)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 155,
      "serving": 190
    },
    "kcal": 126,
    "p": 4.7,
    "c": 10.8,
    "f": 7.0,
    "fib": 6.9,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kondakadalai curry",
      "puttu kadala",
      "kadala curry"
    ]
  },
  {
    "id": "food-coconut-chutney",
    "name": "Coconut Chutney (Thengai Chutney)",
    "category": "Tamil & South Indian",
    "defaultUnit": "tbsp",
    "gramsPerUnit": {
      "tbsp": 18,
      "katori": 60
    },
    "kcal": 232,
    "p": 4.0,
    "c": 8.9,
    "f": 20.3,
    "fib": 5.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "thengai chutney",
      "chutney",
      "coconut chutney",
      "tamil"
    ]
  },
  {
    "id": "food-tomato-chutney",
    "name": "Kara / Tomato Onion Chutney",
    "category": "Tamil & South Indian",
    "defaultUnit": "tbsp",
    "gramsPerUnit": {
      "tbsp": 18,
      "katori": 60
    },
    "kcal": 84,
    "p": 1.9,
    "c": 7.1,
    "f": 5.2,
    "fib": 2.5,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kara chutney",
      "thakkali chutney",
      "chutney",
      "tamil"
    ]
  },
  {
    "id": "food-filter-coffee",
    "name": "South Indian Filter Coffee (Cow Milk & Sugar)",
    "category": "Tamil & South Indian",
    "defaultUnit": "cup",
    "gramsPerUnit": {
      "cup": 150,
      "serving": 150
    },
    "kcal": 65,
    "p": 2.2,
    "c": 7.3,
    "f": 2.8,
    "fib": 0.0,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kaapi",
      "kumbakonam degree coffee",
      "filter kaapi",
      "coffee",
      "tamil"
    ]
  },
  {
    "id": "food-rava-kesari",
    "name": "Rava Kesari (Semolina Ghee Sweet)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 100,
      "serving": 120
    },
    "kcal": 252,
    "p": 3.0,
    "c": 38.9,
    "f": 9.1,
    "fib": 2.3,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "kesari",
      "sheera",
      "halwa",
      "tamil"
    ]
  },
  {
    "id": "food-semiya-payasam",
    "name": "Semiya Payasam (Vermicelli Kheer)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 150,
      "cup": 180
    },
    "kcal": 159,
    "p": 3.8,
    "c": 20.9,
    "f": 6.5,
    "fib": 0.4,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "payasam",
      "kheer",
      "tamil"
    ]
  },
  {
    "id": "food-vermicelli-upma",
    "name": "Semiya Upma (Vermicelli)",
    "category": "Tamil & South Indian",
    "defaultUnit": "katori",
    "gramsPerUnit": {
      "katori": 140,
      "serving": 180
    },
    "kcal": 141,
    "p": 3.7,
    "c": 24.0,
    "f": 3.2,
    "fib": 1.6,
    "dataType": "estimatedRecipe",
    "sourceName": "Standard Recipe Calculation",
    "aliases": [
      "semiya kichadi",
      "vermicelli",
      "tamil"
    ]
  }
];

export const VERIFIED_FOOD_BY_ID = new Map(
  VERIFIED_FOOD_CATALOG.map((item) => [item.id, item]),
);

// Compact prompt guide sent inside Gemini system instruction for ID grounding & realistic unit weights
export const CATALOG_PROMPT_GUIDE = VERIFIED_FOOD_CATALOG.map((item) => {
  const u = item.defaultUnit;
  const g = item.gramsPerUnit?.[u];
  const gNote = g ? `1 ${u}=${g}g` : '';
  return `${item.id}: ${item.name} (${item.kcal}kcal, P${item.p} C${item.c} F${item.f} Fib${item.fib}/100; ${gNote})`;
}).join('\n');

/**
 * Finds a strict reference catalog entry by ID or high-confidence name/alias match.
 */
export function findVerifiedReferenceFood(referenceId, rawName) {
  if (typeof referenceId === 'string' && referenceId.trim()) {
    const exact = VERIFIED_FOOD_BY_ID.get(referenceId.trim());
    if (exact) return exact;
  }
  const q = String(rawName || '').toLowerCase().replace(/[^a-z0-9\s]/g, ' ').replace(/\s+/g, ' ').trim();
  if (!q) return null;
  // Priority: exact name prefix/equality or explicit non-generic alias match
  const genericTokens = new Set(['food', 'fruit', 'vegetables', 'greens', 'rice', 'dal', 'egg', 'chicken', 'fish', 'paneer', 'dosa', 'tamil', 'salad', 'nuts', 'oil', 'milk', 'curd', 'tea', 'coffee', 'vada', 'chutney', 'sambar']);
  let best = null;
  let bestScore = 0;
  for (const item of VERIFIED_FOOD_CATALOG) {
    const cleanName = item.name.toLowerCase().replace(/\([^)]*\)/g, ' ').replace(/[^a-z0-9\s]/g, ' ').replace(/\s+/g, ' ').trim();
    if (cleanName === q) return item;
    if (q.includes(cleanName) && cleanName.length >= 4) {
      const s = 100 + cleanName.length;
      if (s > bestScore) { bestScore = s; best = item; }
    }
    for (const alias of item.aliases || []) {
      const a = alias.toLowerCase().trim();
      if (a.length < 4 || genericTokens.has(a)) continue;
      if (q === a) return item;
      if (q.includes(a)) {
        const s = 60 + a.length;
        if (s > bestScore) { bestScore = s; best = item; }
      }
    }
  }
  return bestScore >= 64 ? best : null;
}
