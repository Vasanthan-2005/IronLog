/**
 * Shared biomechanical muscle mapping & outlier-resilient volume intensity
 * computation matching Flutter's `AnatomyCatalog` across all 26 Z-Anatomy sub-muscles.
 */

export const SUB_MUSCLE_PARENT = {
  chest_upper: 'chest',
  chest_mid: 'chest',
  chest_lower: 'chest',
  anterior_deltoid: 'shoulders',
  lateral_deltoid: 'shoulders',
  posterior_deltoid: 'shoulders',
  biceps: 'biceps',
  brachialis: 'biceps',
  triceps: 'triceps',
  forearm_flexors: 'forearms',
  forearm_extensors: 'forearms',
  rectus_abdominis: 'core',
  obliques: 'core',
  traps_upper: 'back',
  traps_mid_lower: 'back',
  lats: 'back',
  rotator_cuff: 'back',
  lower_back: 'back',
  gluteus_maximus: 'glutes',
  gluteus_medius: 'glutes',
  quadriceps: 'quadriceps',
  adductors: 'quadriceps',
  hamstrings: 'hamstrings',
  gastrocnemius: 'calves',
  soleus: 'calves',
  tibialis_anterior: 'calves',
};

export function normalizeParentSlug(slug) {
  const s = String(slug || '').trim().toLowerCase();
  if (s === 'shoulders' || s === 'delts' || s === 'deltoids') return 'shoulders';
  if (s === 'back' || s === 'lats' || s === 'traps') return 'back';
  if (s === 'biceps' || s === 'arms_biceps') return 'biceps';
  if (s === 'triceps' || s === 'arms_triceps') return 'triceps';
  if (s === 'forearms' || s === 'forearm') return 'forearms';
  if (s === 'quadriceps' || s === 'quads') return 'quadriceps';
  if (s === 'glutes' || s === 'glute') return 'glutes';
  if (s === 'calves' || s === 'calf') return 'calves';
  if (s === 'core' || s === 'abs' || s === 'abdominals') return 'core';
  return s;
}

/**
 * Resolves primary & secondary parent muscle slugs for any exercise, using explicit
 * synced metadata first and accurate biomechanical heuristics as fallback.
 */
export function inferExerciseMuscles({ exerciseName = '', primaryMuscleSlug = '', secondaryMuscleSlugs = [] }) {
  const normPrim = normalizeParentSlug(primaryMuscleSlug);
  const normSecs = Array.isArray(secondaryMuscleSlugs)
    ? secondaryMuscleSlugs.map(normalizeParentSlug).filter((s) => s && s !== normPrim)
    : [];

  if (normPrim) {
    return { primaryMuscleSlug: normPrim, secondaryMuscleSlugs: [...new Set(normSecs)] };
  }

  const lower = String(exerciseName || '').toLowerCase();
  if (!lower) return { primaryMuscleSlug: 'core', secondaryMuscleSlugs: [] };

  if (lower.includes('bench') || lower.includes('chest') || lower.includes('pec') || lower.includes('push-up') || lower.includes('push up') || lower.includes('fly')) {
    return { primaryMuscleSlug: 'chest', secondaryMuscleSlugs: ['shoulders', 'triceps'] };
  }
  if (lower.includes('squat') || lower.includes('leg press') || lower.includes('leg extension') || lower.includes('lunge') || lower.includes('split squat')) {
    return { primaryMuscleSlug: 'quadriceps', secondaryMuscleSlugs: ['glutes', 'core'] };
  }
  if (lower.includes('deadlift') || lower.includes('romanian') || lower.includes('leg curl') || lower.includes('hamstring')) {
    return { primaryMuscleSlug: 'hamstrings', secondaryMuscleSlugs: ['glutes', 'back'] };
  }
  if (lower.includes('hip thrust') || lower.includes('glute') || lower.includes('abduct')) {
    return { primaryMuscleSlug: 'glutes', secondaryMuscleSlugs: ['hamstrings'] };
  }
  if (lower.includes('calf') || lower.includes('calves')) {
    return { primaryMuscleSlug: 'calves', secondaryMuscleSlugs: [] };
  }
  if (lower.includes('pull-up') || lower.includes('pull up') || lower.includes('pulldown') || lower.includes('row') || lower.includes('lat') || lower.includes('shrug') || lower.includes('face pull')) {
    return { primaryMuscleSlug: 'back', secondaryMuscleSlugs: ['biceps', 'forearms'] };
  }
  if (lower.includes('overhead press') || lower.includes('shoulder') || lower.includes('lateral raise') || lower.includes('delt') || lower.includes('arnold')) {
    return { primaryMuscleSlug: 'shoulders', secondaryMuscleSlugs: ['triceps'] };
  }
  if (lower.includes('curl') || lower.includes('bicep') || lower.includes('hammer')) {
    return { primaryMuscleSlug: 'biceps', secondaryMuscleSlugs: ['forearms'] };
  }
  if (lower.includes('tricep') || lower.includes('pushdown') || lower.includes('skullcrusher') || lower.includes('dip')) {
    return { primaryMuscleSlug: 'triceps', secondaryMuscleSlugs: ['chest', 'shoulders'] };
  }
  if (lower.includes('wrist') || lower.includes('forearm') || lower.includes('farmer')) {
    return { primaryMuscleSlug: 'forearms', secondaryMuscleSlugs: [] };
  }
  if (lower.includes('plank') || lower.includes('crunch') || lower.includes('ab') || lower.includes('hang') || lower.includes('sit-up') || lower.includes('oblique') || lower.includes('russian')) {
    return { primaryMuscleSlug: 'core', secondaryMuscleSlugs: [] };
  }
  return { primaryMuscleSlug: 'core', secondaryMuscleSlugs: [] };
}

export function subMuscleWeightsForExercise({ exerciseName = '', muscleSlug = '', isPrimary = true }) {
  const lower = String(exerciseName || '').toLowerCase();
  const norm = normalizeParentSlug(muscleSlug);
  const roleScale = isPrimary ? 1.0 : 0.48;
  let base = {};

  switch (norm) {
    case 'chest':
      if (lower.includes('incline')) base = { chest_upper: 1.0, chest_mid: 0.48, chest_lower: 0.15 };
      else if (lower.includes('decline') || lower.includes('dip')) base = { chest_lower: 1.0, chest_mid: 0.56, chest_upper: 0.16 };
      else base = { chest_mid: 1.0, chest_upper: 0.54, chest_lower: 0.52 };
      break;
    case 'shoulders':
      if (lower.includes('rear') || lower.includes('reverse') || lower.includes('face pull')) base = { posterior_deltoid: 1.0, lateral_deltoid: 0.25 };
      else if (lower.includes('lateral') || lower.includes('upright')) base = { lateral_deltoid: 1.0, anterior_deltoid: 0.35 };
      else if (lower.includes('arnold')) base = { anterior_deltoid: 1.0, lateral_deltoid: 0.84, posterior_deltoid: 0.22 };
      else base = { anterior_deltoid: 1.0, lateral_deltoid: 0.62, posterior_deltoid: 0.16 };
      break;
    case 'biceps':
      if (lower.includes('hammer') || lower.includes('reverse') || lower.includes('cross-body')) base = { brachialis: 1.0, biceps: 0.68 };
      else base = { biceps: 1.0, brachialis: 0.58 };
      break;
    case 'triceps':
      base = { triceps: 1.0 };
      break;
    case 'forearms':
      if (lower.includes('reverse') || lower.includes('extension')) base = { forearm_extensors: 1.0, forearm_flexors: 0.25 };
      else if (lower.includes('wrist curl')) base = { forearm_flexors: 1.0, forearm_extensors: 0.20 };
      else base = { forearm_flexors: 1.0, forearm_extensors: 0.65 };
      break;
    case 'back':
      if (lower.includes('shrug')) base = { traps_upper: 1.0, traps_mid_lower: 0.42 };
      else if (lower.includes('deadlift') || lower.includes('hyperextension') || lower.includes('good morning') || lower.includes('rack pull')) {
        base = { lower_back: 1.0, lats: 0.45, traps_upper: 0.52, traps_mid_lower: 0.45 };
      } else if (lower.includes('face pull') || lower.includes('external')) {
        base = { rotator_cuff: 1.0, traps_mid_lower: 0.78 };
      } else if (lower.includes('pulldown') || lower.includes('pull up') || lower.includes('pull-up') || lower.includes('chin up') || lower.includes('chin-up') || lower.includes('pullover')) {
        base = { lats: 1.0, rotator_cuff: 0.54, traps_mid_lower: 0.46 };
      } else {
        base = { traps_mid_lower: 0.94, lats: 0.90, rotator_cuff: 0.68, lower_back: (lower.includes('bent') || lower.includes('t-bar')) ? 0.48 : 0.22 };
      }
      break;
    case 'core':
      if (lower.includes('oblique') || lower.includes('twist') || lower.includes('side plank') || lower.includes('woodchop')) base = { obliques: 1.0, rectus_abdominis: 0.45 };
      else base = { rectus_abdominis: 1.0, obliques: 0.34 };
      break;
    case 'glutes':
      if (lower.includes('abduct') || lower.includes('clamshell') || lower.includes('lateral')) base = { gluteus_medius: 1.0, gluteus_maximus: 0.32 };
      else base = { gluteus_maximus: 1.0, gluteus_medius: 0.44 };
      break;
    case 'quadriceps':
      if (lower.includes('adduct') || lower.includes('sumo')) base = { adductors: 1.0, quadriceps: 0.55 };
      else if (lower.includes('extension')) base = { quadriceps: 1.0 };
      else base = { quadriceps: 1.0, adductors: 0.42 };
      break;
    case 'hamstrings':
      base = { hamstrings: 1.0 };
      break;
    case 'calves':
      if (lower.includes('seated')) base = { soleus: 1.0, gastrocnemius: 0.42 };
      else if (lower.includes('tibialis')) base = { tibialis_anterior: 1.0 };
      else base = { gastrocnemius: 1.0, soleus: 0.58 };
      break;
    default:
      base = {};
      break;
  }

  const out = {};
  for (const [k, v] of Object.entries(base)) {
    out[k] = v * roleScale;
  }
  return out;
}

/**
 * Outlier-resilient biomechanical intensity computation combining training volume
 * and working set credit with logarithmic compression so heavy leg movements
 * do not erase upper-body isolation work.
 */
function dampenedStimulusLoad({ completedSets, totalVolumeKg, totalTimedSeconds }) {
  const setTerm = Math.max(0, Number(completedSets) || 0);
  const volKg = Math.max(0, Number(totalVolumeKg) || 0);
  const timedSec = Math.max(0, Number(totalTimedSeconds) || 0);
  if (setTerm <= 0) return 0;
  // Blend set count with log-compressed volume + timed effort cleanly.
  const volBonus = volKg > 0 ? Math.log1p(volKg / 120) * 1.65 : 0;
  const timedBonus = timedSec > 0 ? Math.log1p(timedSec / 25) * 1.25 : 0;
  return setTerm * 0.7 + volBonus + timedBonus;
}

function robustNormalizeScores(rawMap, minNonZero) {
  const entries = Object.entries(rawMap).filter(([, v]) => v > 0);
  if (entries.length === 0) return {};
  const values = entries.map(([, v]) => v).sort((a, b) => a - b);
  const maxVal = values[values.length - 1];
  // 85th-percentile reference prevents a single extreme movement from washing out others.
  const p85Idx = Math.min(values.length - 1, Math.floor((values.length - 1) * 0.85));
  const p85 = values[p85Idx];
  const ref = Math.max(maxVal * 0.65, p85, 1e-6);

  const out = {};
  for (const [k, v] of entries) {
    // Log-tapered normalization stays smooth across moderate & extreme volumes.
    const ratio = v / ref;
    const score = Math.sqrt(Math.min(1.6, ratio) / 1.6) * 0.88 + Math.min(1.0, v / maxVal) * 0.12;
    out[k] = Math.round(Math.min(1.0, Math.max(minNonZero, score)) * 1000) / 1000;
  }
  return out;
}

export function computeAnatomyProfile(exerciseWorkloads = []) {
  const rawSub = {};
  const rawParent = {};
  const parentSets = {};
  const parentVolumeKg = {};
  const parentTimedSec = {};
  const primarySubKeys = new Set();
  const secondarySubKeys = new Set();

  for (const ex of exerciseWorkloads) {
    const sets = Number(ex.completedSets) || 0;
    if (sets <= 0) continue;
    const volKg = Number(ex.totalVolumeKg) || 0;
    const timedSec = Number(ex.totalTimedSeconds) || 0;

    const { primaryMuscleSlug, secondaryMuscleSlugs } = inferExerciseMuscles({
      exerciseName: ex.exerciseName,
      primaryMuscleSlug: ex.primaryMuscleSlug,
      secondaryMuscleSlugs: ex.secondaryMuscleSlugs,
    });

    const stimulus = dampenedStimulusLoad({
      completedSets: sets,
      totalVolumeKg: volKg,
      totalTimedSeconds: timedSec,
    });
    if (stimulus <= 0) continue;

    parentSets[primaryMuscleSlug] = (parentSets[primaryMuscleSlug] || 0) + sets;
    parentVolumeKg[primaryMuscleSlug] = (parentVolumeKg[primaryMuscleSlug] || 0) + volKg;
    parentTimedSec[primaryMuscleSlug] = (parentTimedSec[primaryMuscleSlug] || 0) + timedSec;
    rawParent[primaryMuscleSlug] = (rawParent[primaryMuscleSlug] || 0) + stimulus;

    const primWeights = subMuscleWeightsForExercise({
      exerciseName: ex.exerciseName,
      muscleSlug: primaryMuscleSlug,
      isPrimary: true,
    });
    for (const [subKey, w] of Object.entries(primWeights)) {
      rawSub[subKey] = (rawSub[subKey] || 0) + stimulus * w;
      primarySubKeys.add(subKey);
      secondarySubKeys.delete(subKey);
    }

    for (const secSlug of secondaryMuscleSlugs) {
      if (secSlug === primaryMuscleSlug) continue;
      rawParent[secSlug] = (rawParent[secSlug] || 0) + stimulus * 0.45;
      parentVolumeKg[secSlug] = (parentVolumeKg[secSlug] || 0) + Math.round(volKg * 0.45);
      const secWeights = subMuscleWeightsForExercise({
        exerciseName: ex.exerciseName,
        muscleSlug: secSlug,
        isPrimary: false,
      });
      for (const [subKey, w] of Object.entries(secWeights)) {
        rawSub[subKey] = (rawSub[subKey] || 0) + stimulus * w;
        if (!primarySubKeys.has(subKey)) {
          secondarySubKeys.add(subKey);
        }
      }
    }
  }

  const subMuscleScores = robustNormalizeScores(rawSub, 0.14);
  const parentScores = robustNormalizeScores(rawParent, 0.18);

  const muscleDistribution = Object.keys(parentScores)
    .map((slug) => ({
      muscleSlug: slug,
      intensity: parentScores[slug],
      completedSets: parentSets[slug] || 0,
      volumeKg: Math.round(parentVolumeKg[slug] || 0),
      timedSeconds: Math.round(parentTimedSec[slug] || 0),
    }))
    .sort((a, b) => b.intensity - a.intensity || b.volumeKg - a.volumeKg);

  return {
    subMuscleScores,
    parentScores,
    parentSetCounts: parentSets,
    primarySubKeys: Array.from(primarySubKeys),
    secondarySubKeys: Array.from(secondarySubKeys),
    muscleDistribution,
  };
}
