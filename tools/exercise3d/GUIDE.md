# Exercise demonstrations: authoring guide

We build a 3D demonstration (rigged anatomical athlete + equipment, animated) for every exercise of a fitness app.
You write Python functions that describe a pose for a movement phase `s`; joint angles are solved. The result is baked
for a male (1.91 m) and a female (1.62 m) athlete and played back in the app from every side, so it must look right in 3D.

Run everything from the folder `motion`.

## Files (read these first, they are short)
- `human.py` – `Body(g)` with measurements and `solve(pose)`; `prim.py` – geometry building blocks and the material palette `MAT`;
  `gym.py` – equipment registry `GYM` + shared parts (`tower`, `stack`, `pulley`, `cable`, `strut`, `line`, bench …);
  `moves.py` – registry `@move(...)`, pose helpers (`stand`, `squat`, `hinge`, `supine`, `bench`, `hang`, `held`, `phase`, `mix` …);
  `m_free.py` – worked examples.
- Put new equipment into a `gym_*.py` and new exercises into an `m_*.py` of its kind.

## Coordinates and pose
- Metres, y up, floor y=0. The athlete stands at the origin facing +z; the athlete's LEFT side is +x. Lying on the back = `pel=(-90,)`, head towards -z.
- Everything about the body scales with `b.k` (height/1.80); real equipment does NOT scale. Adjustable parts (seat height, back pad, roller, footplate,
  pulley height) must be separate nodes that are set per athlete, exactly like in a real gym, so that both athletes fit.
- `b.sh, b.sw` shoulder height / half width, `b.hip, b.hw` hip joint height / half width, `b.L1, b.L2` upper arm / forearm, `b.T1, b.T2` thigh / shin, `b.ank` ankle height,
  `b.trunk` hip–shoulder, `b.back_hip, b.back_chest, b.front_chest, b.front_hip` distance from the hip-joint line to the skin (behind / in front), `b.v_sh` shoulder relative to the hips.
- pose dict: `hip` = middle between the hip joints (world); `pel=(pitch forward, roll, yaw)`; `spine=(flex, side, twist)`; `head=(pitch, yaw)` or `gaze=world direction`.
  - `arms=` (both, written for the LEFT side and mirrored) or `L=`/`R=` (world coordinates, for asymmetrical work). Hand on a handle: `at`=centre of the grip, `thumb`=direction along the handle towards the
    thumb side, `pole`=direction in which the elbow points, optional `r` handle radius, `hand` (`bar, thick, hook, clasp, flat, open, cup, pinch, fist, relaxed`), `wrist` bend, `free=True` (handle may turn with the forearm).
    Flat hand: `palm`+`fing`. By direction: `dir` upper arm, `flex` elbow angle, `fore` side to which the forearm bends, `thumb`.
    Left hand, overhand/pronated on a bar in front: thumb (-1,0,0); underhand: (1,0,0); neutral: (0,0,1) or (0,1,0).
  - `legs=` or `LL=`/`RL=`: foot on the floor `at=(x,z)` below the ankle, `yaw` toes out, `heel` raised angle, `y` height of the surface; or `ank` (ankle position) + `Rf` (3x3 foot orientation, identity = flat, pointing +z), `pole` = knee direction;
    or `thigh` direction + `flex` + `pole` + `point`; `toe` bend.
- returned object `o` of `solve`: `handL/R` (rotation, grip centre), `axL`, `elbowL`, `shoulderL`, `wristL`, `kneeL`, `ankleL`, `footL`, `hipjL`, `chest` (rotation, position), `head`, `kflexL`, `err` (metres a target is out of reach).
- `@move(id, name, cam=yaw, pitch=, t=(hold start, go, hold end, return) seconds, labels=(4 short cue texts), cyc=seconds, n=samples)`; `f(b, s)` returns `(pose, props)`.
  `s=0` is the start position, `s=1` the end (contracted / bottom) position; the app plays there and back. `cyc>0` = endless loop, s runs 0..1 and must close (use sin/cos of 2*pi*s);
  for loops give `labels=((0.0,'text'),(0.5,'text'))`.
- Camera yaw: 0 = in front of the athlete, 90 = from the athlete's left, 180 = behind. Choose the default view that shows the movement and the working muscle best, without equipment in the way.
- props: `{node: (position, rotation 3x3[, scale])}` or a function of `o`. Copies: `'dumbbell'`, `'dumbbell#2'`, `'cable#3'` … (the copies allowed are declared in `piece(name, p, copies)`).
  Cables: `'cable#n': line(a, b)`; cables must stay tight and the weight stack must rise by the length the cable is pulled.

## Quality bar (this is the most important part)
1. Correct technique as a good coach would show it: full but healthy range of motion, neutral spine unless the exercise bends it, shoulders/elbows/knees tracking correctly, correct grip, start and end positions as in standard references.
2. Machines work like real ones: levers turn about their pivots, pads touch the body where they should, the machine's joint is in line with the athlete's joint (knee, shoulder, elbow …), hands stay on the handles, feet on the plates.
3. Equipment looks like good modern gym equipment (frame `frame`, moving levers `light`/`steel`, pads `pad` with `accent` seam): simple, solid, correct proportions; at most about 4000 triangles per machine; build shared parts once and reuse them.
4. Nothing passes through the body or through other equipment; nothing floats. Keep the athlete visible: slim frames, towers beside or behind the athlete, not between default camera and athlete.
5. Both athletes, all phases. Smooth: no jumps, no sudden flips.

## Workflow
- `python sheet.py out.png m_<yours> [ids…]` contact sheet (male start/half/end, female start/end, other angle); `python big.py out.png m_<yours> 10:m:1:35 10:f:0:90` large pictures (id:m|f:s:yaw[:pitch]). LOOK at the pictures (Read tool) for every exercise, in several angles, and fix what is wrong. Red number = target out of reach in mm.
- `python check.py m_<yours> [ids…]` automatic checks (reach, joint limits, floor, body inside equipment, flips, loop closure). Get rid of every note, or explain why it is harmless (e.g. 12–15 mm of soft tissue at a pad).
- `python technique.py m_<yours> [ids…]` measures the joint angles and names everything outside the ranges in `SPEC`. Fix the movement, not the range, unless a coaching guide gives another range.
- Name output pictures with your own prefix.
