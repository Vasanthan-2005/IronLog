#!/usr/bin/env bash
# Builds the movements, the equipment and the list pictures and copies them into the app.
# Only movements whose code changed are sampled again (add --all to force it).
set -euo pipefail
cd "$(dirname "$0")"
PY=${PYTHON:-python}; APP=../../mobile; ASSETS=$APP/assets/exercise3d; export PYTHONUTF8=1
MODULES="m_free m_db m_bw m_walk m_machines m_cables m_cardio m_sport"
mkdir -p out && cp $ASSETS/athlete_*.glb out/

(cd motion
 pids=(); for i in 0 1 2; do $PY bakem.py moves $i/3 $MODULES "$@" & pids+=($!); done; for p in "${pids[@]}"; do wait "$p"; done
 $PY bakem.py pack $MODULES && $PY bakem.py gym $MODULES)
node js/ground.mjs out/ex/gym
cp out/ex/motions.* $ASSETS/ && cp out/ex/gym/*.glb $ASSETS/gym/

# The colours of the pictures come from the app itself.
(cd $APP && flutter test tool/exercise_colours.dart)
cp $APP/build/exercise_colours.json web/cols.json
pids=(); for i in 0 1 2; do node web/pics.mjs out/ex/pictures web/cols.json $i/3 & pids+=($!); done; for p in "${pids[@]}"; do wait "$p"; done
cp out/ex/pictures/*.webp $ASSETS/pictures/
