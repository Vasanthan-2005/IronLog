# 3D exercise demonstrations

These tools make the files in `mobile/assets/exercise3d`: the movements, the gym equipment and the list pictures.

## Add or change an exercise

1. Describe the movement in one of the `motion/m_*.py` files and new equipment in a `motion/gym_*.py` file. `GUIDE.md` explains how, and `m_free.py` has short examples. The number in `@move(...)` is the end of the exercise id in the app.
2. Look at it and check it, from the folder `motion`:
   ```
   python sheet.py ../out/sheet.png m_free 1 2     # small pictures of both athletes
   python big.py ../out/big.png m_free 1:m:1:35    # large picture: exercise, m or f, phase, camera angle
   python check.py m_free 1 2                      # reach, joint limits, collisions, jumps
   python technique.py m_free 1 2                  # is it good technique? angles against the ranges of coaching guides
   ```
   After the build, `node web/review.mjs <out folder> 0/1 m 1 2` draws start, middle and end from the side and from the front, as the app draws them.
3. `bash build.sh` builds everything and copies it into the app. Then run `flutter test test/exercise_motion_test.dart` in `mobile`.

A new exercise needs its ranges in `SPEC` of `motion/technique.py`. `python technique.py --md ../TECHNIQUE.md` writes the result for all exercises to `TECHNIQUE.md`. `AUDIT.md` says for each exercise whether its demonstration was found correct and what was changed.

For a new catalogue exercise also add it to `motion/data/catalogue.json` (name, muscles, equipment).

## Setup

- Python 3.12 or newer: `pip install -r requirements.txt`
- Node 22 or newer: `npm install`
- Google Chrome; set `CHROME` if it is not in the usual Windows folder
- Filament for the web, the same version as in `mobile/android/app/build.gradle.kts`: unpack `filament.js` and `filament.wasm` of its web release into `web/filament/`

## Folders

- `motion/`: skeleton and pose solver (`human.py`), equipment (`prim.py`, `gym*.py`), movements (`moves.py`, `m_*.py`; the sports are in `m_sport.py` and `gym_sport.py`), checks, preview, export (`bakem.py`)
- `js/`: writes the GLB files; `belly.mjs` adds the map that lets the colour of a trained muscle glow in its middle and fade towards its edges; `waist.mjs` raises the waistband of the male athlete (run it once on the file that `belly.mjs` wrote); `light.mjs` makes the two bodies of the muscle map light enough for a phone (run it last); `web.mjs` writes the even smaller copies that the MYVERSE website shows
- `web/`: draws the pictures with the same engine as the app; `figures.mjs` draws the muscle maps in `body/maps` from the 3D bodies
- `body/`: how the two athletes, the still female body and the muscle maps were made. This is a record of the method. It does not run on its own: it needs the MakeHuman and Z-Anatomy sources and intermediate files that are too large for this repository.

Sources and licences are in `mobile/assets/anatomy/NOTICE.txt` and `mobile/assets/exercise3d/NOTICE.txt`.
