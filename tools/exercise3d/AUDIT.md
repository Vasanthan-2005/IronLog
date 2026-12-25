# Audit of the exercise demonstrations

December 2026. Every demonstration in the app was looked at on both athletes, from the side and from the front, at the
start, the middle and the end of the repetition, and measured (see `TECHNIQUE.md`).

| Result | Demonstrations |
|---|---|
| Correct | 143 |
| Incorrect, corrected | 29 |
| Missing, added | 10 |
| Total | 182 |

169 are exercises of the catalogue: each has a demonstration of its own, which a test in the app makes sure of. 3 are
cardio activities and 10 are sports. The sports had only a symbol before, and dancing borrowed the movement of aerobics.

## What was checked for each one

1. It is the exercise that the name says, with the right equipment.
2. The start position.
3. The path of the weight or the body, and how far it goes.
4. Joints: elbows, wrists, shoulders, back, hips, knees and feet stay in line, nothing bends the wrong way.
5. The body rests where it should: on the bench, the seat, the pad, the floor or the handles.
6. The end position and the way back.
7. The marked muscles are the ones that the exercise trains.
8. No limb passes through the body or the equipment, and nothing jumps.

Points 3 and 4 are also measured, against the ranges that common coaching guides give: 623 limits, none outside. Point 8
is also checked by `motion/check.py`.

**What this cannot do:** the judgement is ours, from pictures and measured angles. No certified coach or physiotherapist
has looked at the demonstrations. Have one look at them before the app is sold or used for people in rehabilitation.

## Corrected in this audit

| No. | Exercise | What was wrong | Now |
|---|---|---|---|
| 1 | Barbell Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 2 | Incline Barbell Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 3 | Decline Barbell Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 4 | Dumbbell Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 5 | Incline Dumbbell Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 6 | Dumbbell Chest Fly | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 16 | Conventional Deadlift | Hips started far too high: the back lay almost flat (75° off upright), more a stiff-legged deadlift. The same exercise as the Romanian deadlift to look at. | Starts with bent knees (97°), hips lower, back 64° off upright, the head in line with the back |
| 33 | Seated Dumbbell Shoulder Press | The male athlete hovered above the seat | Sits on the seat, back on the pad |
| 34 | Arnold Press | The male athlete hovered above the seat | Sits on the seat, back on the pad |
| 40 | Bent-Over Dumbbell Rear Delt Fly | The arms began in front of the head and went up at a slant, so the front of the shoulder worked too | Arms hang straight down and rise straight out to the sides to shoulder height, elbows slightly bent |
| 50 | Incline Dumbbell Curl | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 52 | EZ Bar Preacher Curl | The athlete hovered above the seat; her chest did not reach the pad | Seat at the right height, chest and upper arms on the pad |
| 53 | Dumbbell Concentration Curl | The body hovered up to 4 cm above the bench | Sits on the bench |
| 59 | Close-Grip Barbell Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 60 | EZ Bar Skullcrusher | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 64 | Seated Dumbbell Overhead Extension | The elbows stopped near a right angle: half the movement | The dumbbell goes down behind the head, elbows bent 128° |
| 71 | Barbell Wrist Curl | The body hovered above the bench and leaned over too far | Sits on the bench, forearms on the thighs |
| 73 | Dumbbell Wrist Curl | The body hovered above the bench and leaned over too far | Sits on the bench, forearms on the thighs |
| 96 | Barbell Romanian Deadlift | The bar went almost to the floor with the back nearly level, which most people reach only by rounding it | Stops just below the knee, back 76° off upright, knees slightly bent |
| 97 | Dumbbell Romanian Deadlift | As the barbell version: too deep | Stops at the middle of the shin, back 77° off upright |
| 140 | Russian Twist | The hips floated above the mat and the ball cut into the thigh | Sits on the mat, the ball passes beside the hips |
| 170 | Smith Machine Flat Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 300 | Decline Dumbbell Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 301 | Incline Dumbbell Fly | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 302 | Incline Machine Chest Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 304 | Smith Machine Incline Bench Press | The shoulder blades of the female athlete did not touch the bench | Shoulder blades, head and hips on the pad |
| 350 | Reverse Wrist Curl | The body hovered above the bench and leaned over too far | Sits on the bench, forearms on the thighs |
| 361 | Trap Bar Deadlift | Hips too high at the start (back 69° off upright) for a pull between the legs | Lower start: knees 102°, back 58° off upright |
| 395 | Power Clean | Started with nearly straight legs and a flat back | Starts from a proper lift-off position: knees 101°, back 60° off upright, then the extension and the catch on the shoulders |

The male athlete also had a light spot at the waistband when the hips were bent far (deadlifts, seated exercises). His
shorts now sit higher (`js/waist.mjs`). This was a fault of the figure, not of a movement.

## For a closer look by a person

- Cricket: when the bat comes down again after the stroke, the skin of the front forearm turns quickly once (about a
  twentieth of a second).
- Badminton: the wrist is bent up to 90° for a moment after the hit.

## All demonstrations

### Chest

| No. | Exercise | Result |
|---|---|---|
| 1 | Barbell Bench Press | Incorrect, corrected |
| 2 | Incline Barbell Bench Press | Incorrect, corrected |
| 3 | Decline Barbell Bench Press | Incorrect, corrected |
| 4 | Dumbbell Bench Press | Incorrect, corrected |
| 5 | Incline Dumbbell Press | Incorrect, corrected |
| 6 | Dumbbell Chest Fly | Incorrect, corrected |
| 8 | Cable Crossover Fly | Correct |
| 10 | Machine Chest Press | Correct |
| 11 | Pec Deck Machine Fly | Correct |
| 13 | Chest Dip | Correct |
| 15 | Push-Up | Correct |
| 160 | Floor Press (Dumbbell) | Correct |
| 170 | Smith Machine Flat Bench Press | Incorrect, corrected |
| 300 | Decline Dumbbell Press | Incorrect, corrected |
| 301 | Incline Dumbbell Fly | Incorrect, corrected |
| 302 | Incline Machine Chest Press | Incorrect, corrected |
| 303 | Low-to-High Cable Fly | Correct |
| 304 | Smith Machine Incline Bench Press | Incorrect, corrected |
| 305 | Incline Push-Up | Correct |
| 306 | Dumbbell Pullover | Correct |

### Back

| No. | Exercise | Result |
|---|---|---|
| 16 | Conventional Deadlift | Incorrect, corrected |
| 17 | Barbell Bent-Over Row | Correct |
| 19 | T-Bar Row | Correct |
| 22 | Pull-Up | Correct |
| 24 | Assisted Pull-Up | Correct |
| 25 | Wide-Grip Lat Pulldown | Correct |
| 26 | Close-Grip Neutral Pulldown | Correct |
| 27 | Seated Cable Row | Correct |
| 28 | Straight-Arm Cable Pulldown | Correct |
| 30 | Barbell Shrug | Correct |
| 31 | Back Extension | Correct |
| 148 | Rowing Ergometer | Correct |
| 157 | Dumbbell Row | Correct |
| 158 | Bent Over Row (Dumbbell) | Correct |
| 159 | Shrug (Dumbbell) | Correct |
| 165 | Chin Up | Correct |
| 178 | Machine Seated Row | Correct |
| 310 | Chest-Supported Dumbbell Row | Correct |
| 311 | Chest-Supported T-Bar Row | Correct |
| 312 | Reverse-Grip Lat Pulldown | Correct |
| 313 | Single-Arm Cable Row | Correct |
| 314 | Inverted Row | Correct |
| 315 | Rack Pull | Correct |
| 395 | Power Clean | Incorrect, corrected |

### Shoulders

| No. | Exercise | Result |
|---|---|---|
| 32 | Barbell Overhead Press | Correct |
| 33 | Seated Dumbbell Shoulder Press | Incorrect, corrected |
| 34 | Arnold Press | Incorrect, corrected |
| 36 | Cable Lateral Raise | Correct |
| 37 | Machine Lateral Raise | Correct |
| 38 | Dumbbell Front Raise | Correct |
| 39 | Reverse Pec Deck Fly | Correct |
| 40 | Bent-Over Dumbbell Rear Delt Fly | Incorrect, corrected |
| 41 | Cable Face Pull | Correct |
| 42 | Machine Shoulder Press | Correct |
| 161 | Upright Row (Dumbbell) | Correct |
| 164 | Lateral Raise (Dumbbell) | Correct |
| 166 | Warm Up | Correct |
| 320 | Landmine Press | Correct |
| 321 | Push Press | Correct |
| 322 | Cable Front Raise | Correct |
| 323 | Cable Rear Delt Fly | Correct |
| 324 | Smith Machine Shoulder Press | Correct |
| 325 | Pike Push-Up | Correct |

### Biceps

| No. | Exercise | Result |
|---|---|---|
| 47 | Barbell Biceps Curl | Correct |
| 48 | EZ Bar Curl | Correct |
| 49 | Alternating Dumbbell Curl | Correct |
| 50 | Incline Dumbbell Curl | Incorrect, corrected |
| 51 | Dumbbell Hammer Curl | Correct |
| 52 | EZ Bar Preacher Curl | Incorrect, corrected |
| 53 | Dumbbell Concentration Curl | Incorrect, corrected |
| 54 | Cable Straight-Bar Curl | Correct |
| 163 | Bicep Curl (Dumbbell) | Correct |
| 330 | Machine Preacher Curl | Correct |
| 331 | Cable Rope Hammer Curl | Correct |
| 332 | Spider Curl | Correct |

### Triceps

| No. | Exercise | Result |
|---|---|---|
| 59 | Close-Grip Barbell Bench Press | Incorrect, corrected |
| 60 | EZ Bar Skullcrusher | Incorrect, corrected |
| 61 | Cable Rope Pushdown | Correct |
| 63 | Overhead Cable Rope Extension | Correct |
| 64 | Seated Dumbbell Overhead Extension | Incorrect, corrected |
| 66 | Cable Triceps Kickback | Correct |
| 67 | Triceps Parallel Bar Dip | Correct |
| 69 | Bench Dip | Correct |
| 70 | Diamond Push-Up | Correct |
| 162 | Triceps Pushdown | Correct |
| 340 | Single-Arm Cable Pushdown | Correct |
| 341 | Assisted Dip | Correct |
| 342 | Seated Dip Machine | Correct |
| 343 | Dumbbell Triceps Kickback | Correct |

### Forearms

| No. | Exercise | Result |
|---|---|---|
| 71 | Barbell Wrist Curl | Incorrect, corrected |
| 73 | Dumbbell Wrist Curl | Incorrect, corrected |
| 76 | Dumbbell Farmer Walk | Correct |
| 78 | Dead Hang | Correct |
| 350 | Reverse Wrist Curl | Incorrect, corrected |
| 351 | Behind-the-Back Wrist Curl | Correct |
| 352 | Reverse Barbell Curl | Correct |
| 353 | Forearm Roller | Correct |
| 354 | Wrist Curl Machine | Correct |
| 355 | Cable Wrist Curl | Correct |
| 356 | Hand Gripper | Correct |
| 357 | Plate Pinch Hold | Correct |

### Quadriceps

| No. | Exercise | Result |
|---|---|---|
| 81 | Barbell Back Squat | Correct |
| 82 | Barbell Front Squat | Correct |
| 83 | Goblet Squat | Correct |
| 84 | 45-Degree Leg Press | Correct |
| 85 | Hack Squat Machine | Correct |
| 86 | Seated Leg Extension | Correct |
| 87 | Bulgarian Split Squat | Correct |
| 88 | Dumbbell Walking Lunge | Correct |
| 90 | Smith Machine Squat | Correct |
| 145 | Treadmill Run | Correct |
| 147 | Outdoor Run | Correct |
| 149 | Stationary Spin Bike | Correct |
| 152 | Elliptical Trainer | Correct |
| 224 | Outdoor Cycling | Correct |
| 227 | Burpee | Correct |
| 231 | Walking | Correct |
| 232 | Jogging | Correct |
| 361 | Trap Bar Deadlift | Incorrect, corrected |
| 363 | Dumbbell Step-Up | Correct |
| 364 | Dumbbell Reverse Lunge | Correct |
| 365 | Bodyweight Squat | Correct |
| 366 | Wall Sit | Correct |
| 396 | Dumbbell Thruster | Correct |

### Hamstrings

| No. | Exercise | Result |
|---|---|---|
| 96 | Barbell Romanian Deadlift | Incorrect, corrected |
| 97 | Dumbbell Romanian Deadlift | Incorrect, corrected |
| 99 | Lying Leg Curl | Correct |
| 100 | Seated Leg Curl | Correct |
| 106 | Kettlebell Swing | Correct |
| 234 | Dynamic Stretching | Correct |
| 362 | Good Morning | Correct |
| 367 | Standing Leg Curl | Correct |
| 368 | Nordic Hamstring Curl | Correct |

### Glutes

| No. | Exercise | Result |
|---|---|---|
| 108 | Barbell Hip Thrust | Correct |
| 109 | Barbell Glute Bridge | Correct |
| 112 | Cable Glute Kickback | Correct |
| 113 | Seated Hip Abduction Machine | Correct |
| 119 | Seated Hip Adduction Machine | Correct |
| 146 | Incline Treadmill Walk | Correct |
| 151 | Stair Climber | Correct |
| 360 | Sumo Deadlift | Correct |
| 369 | Cable Pull-Through | Correct |
| 370 | Hip Thrust Machine | Correct |
| 371 | Glute Kickback Machine | Correct |

### Calves

| No. | Exercise | Result |
|---|---|---|
| 120 | Standing Machine Calf Raise | Correct |
| 121 | Seated Calf Raise | Correct |
| 122 | Leg Press Calf Raise | Correct |
| 153 | Jump Rope | Correct |
| 233 | Jumping Jacks | Correct |
| 372 | Standing Dumbbell Calf Raise | Correct |
| 373 | Tibialis Raise | Correct |

### Core

| No. | Exercise | Result |
|---|---|---|
| 130 | Hanging Leg Raise | Correct |
| 131 | Hanging Knee Raise | Correct |
| 132 | Kneeling Cable Crunch | Correct |
| 133 | Ab Wheel Rollout | Correct |
| 135 | Forearm Plank | Correct |
| 136 | Side Plank | Correct |
| 140 | Russian Twist | Incorrect, corrected |
| 141 | Bicycle Crunch | Correct |
| 216 | Abdominal Crunch (Bodyweight) | Correct |
| 380 | Ab Crunch Machine | Correct |
| 381 | Decline Sit-Up | Correct |
| 382 | Reverse Crunch | Correct |
| 383 | Lying Leg Raise | Correct |
| 384 | Mountain Climber | Correct |
| 385 | Cable Woodchop | Correct |
| 386 | Pallof Press | Correct |
| 387 | Dead Bug | Correct |
| 388 | Hollow Body Hold | Correct |

### Cardio activities and sports

| Name in the files | Activity | Result |
|---|---|---|
| other_sport | Agility Drill | Missing, added |
| badminton | Badminton | Missing, added |
| basketball | Basketball | Missing, added |
| cricket | Cricket | Missing, added |
| dancing | Dancing | Missing, added |
| football | Football | Missing, added |
| hiking | Hiking | Correct |
| skating | Skating | Missing, added |
| swimming | Swimming | Correct |
| table_tennis | Table Tennis | Missing, added |
| tennis | Tennis | Missing, added |
| treadmill_walk | Treadmill Walking | Correct |
| volleyball | Volleyball | Missing, added |
