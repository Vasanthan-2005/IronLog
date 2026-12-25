import React, { lazy, Suspense, useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { AdminAuthRevokedError, AdminUserDetailResponse, fetchAdminUserDetail } from '../api';
import type { CameraAnglePreset, MuscleSelectionInfo } from './Anatomy3DCanvas';
import { SparkAreaChart } from './TelemetryCharts';
import { getSwrCache, makeCacheKey, setSwrCache } from '../swrCache';

const LazyAnatomy3DCanvas = lazy(() =>
  import('./Anatomy3DCanvas').then((m) => ({ default: m.Anatomy3DCanvas })),
);

export type AnatomyModalRange = '7d' | '30d' | '3m' | '6m' | 'all';

export interface ModalMuscleItem {
  id: string;
  view: 'front' | 'back';
  name: string;
  clinicalName: string;
  description: string;
  subKeys: string[];
  parentSlug: string;
}

export const MODAL_MUSCLE_ITEMS: ModalMuscleItem[] = [
  // Front (10)
  {
    id: 'chest',
    view: 'front',
    name: 'Chest',
    clinicalName: 'Pectoralis Major, Pectoralis Minor',
    description: 'The chest muscles help you push, press and bring your arms together.',
    subKeys: ['chest_upper', 'chest_mid', 'chest_lower'],
    parentSlug: 'chest',
  },
  {
    id: 'shoulders',
    view: 'front',
    name: 'Shoulders',
    clinicalName: 'Anterior, Lateral Deltoids',
    description: 'Drives overhead pressing, lateral abduction and shoulder joint stability.',
    subKeys: ['anterior_deltoid', 'lateral_deltoid'],
    parentSlug: 'shoulders',
  },
  {
    id: 'biceps',
    view: 'front',
    name: 'Biceps',
    clinicalName: 'Biceps Brachii, Brachialis',
    description: 'Powers elbow flexion and forearm supination during pulling movements.',
    subKeys: ['biceps', 'brachialis'],
    parentSlug: 'biceps',
  },
  {
    id: 'forearms',
    view: 'front',
    name: 'Forearms',
    clinicalName: 'Brachioradialis, Flexors & Extensors',
    description: 'Generates grip strength, wrist stabilization and lower-arm power.',
    subKeys: ['forearm_flexors', 'forearm_extensors'],
    parentSlug: 'forearms',
  },
  {
    id: 'abs',
    view: 'front',
    name: 'Abs',
    clinicalName: 'Rectus Abdominis',
    description: 'Flexes the lumbar spine and braces the anterior core under heavy load.',
    subKeys: ['rectus_abdominis'],
    parentSlug: 'core',
  },
  {
    id: 'obliques',
    view: 'front',
    name: 'Obliques',
    clinicalName: 'External Abdominal Obliques',
    description: 'Controls torso rotation, lateral flexion and anti-rotation bracing.',
    subKeys: ['obliques'],
    parentSlug: 'core',
  },
  {
    id: 'quadriceps',
    view: 'front',
    name: 'Quadriceps',
    clinicalName: 'Rectus Femoris, Vastus Group',
    description: 'Extends the knee to drive squatting, lunging and explosive leg extension.',
    subKeys: ['quadriceps'],
    parentSlug: 'quadriceps',
  },
  {
    id: 'adductors',
    view: 'front',
    name: 'Adductors',
    clinicalName: 'Adductor Longus, Magnus & Gracilis',
    description: 'Draws the femur inward and stabilizes hip depth during lower-body lifts.',
    subKeys: ['adductors'],
    parentSlug: 'quadriceps',
  },
  {
    id: 'tibialis_anterior',
    view: 'front',
    name: 'Tibialis Anterior',
    clinicalName: 'Tibialis Anterior',
    description: 'Dorsiflexes and inverts the ankle to stabilize gait and athletic deceleration.',
    subKeys: ['tibialis_anterior'],
    parentSlug: 'calves',
  },
  {
    id: 'calves_front',
    view: 'front',
    name: 'Calves',
    clinicalName: 'Gastrocnemius & Soleus',
    description: 'Controls ankle plantarflexion for sprinting, jumping and standing stability.',
    subKeys: ['gastrocnemius', 'soleus'],
    parentSlug: 'calves',
  },

  // Back (10)
  {
    id: 'trapezius',
    view: 'back',
    name: 'Trapezius',
    clinicalName: 'Upper, Middle & Lower Trapezius',
    description: 'Elevates, retracts and depresses the scapula during heavy pulls and shrugs.',
    subKeys: ['traps_upper', 'traps_mid_lower'],
    parentSlug: 'back',
  },
  {
    id: 'rear_deltoids',
    view: 'back',
    name: 'Rear Deltoids',
    clinicalName: 'Posterior Deltoid',
    description: 'Externally rotates and horizontally abducts the shoulder for posture balance.',
    subKeys: ['posterior_deltoid'],
    parentSlug: 'shoulders',
  },
  {
    id: 'latissimus_dorsi',
    view: 'back',
    name: 'Latissimus Dorsi',
    clinicalName: 'Latissimus Dorsi',
    description: 'Broadest back muscle responsible for vertical pulldowns, pull-ups and rows.',
    subKeys: ['lats'],
    parentSlug: 'back',
  },
  {
    id: 'rhomboids',
    view: 'back',
    name: 'Rhomboids',
    clinicalName: 'Rhomboids, Teres & Infraspinatus',
    description: 'Retracts the shoulder blades and stabilizes the glenohumeral joint.',
    subKeys: ['rotator_cuff'],
    parentSlug: 'back',
  },
  {
    id: 'triceps',
    view: 'back',
    name: 'Triceps',
    clinicalName: 'Triceps Brachii (Long, Lateral & Medial)',
    description: 'Provides elbow extension and lockout strength across all pressing patterns.',
    subKeys: ['triceps'],
    parentSlug: 'triceps',
  },
  {
    id: 'lower_back',
    view: 'back',
    name: 'Lower Back',
    clinicalName: 'Erector Spinae',
    description: 'Supports spinal extension, hinging mechanics and torso rigidity.',
    subKeys: ['lower_back'],
    parentSlug: 'back',
  },
  {
    id: 'glutes',
    view: 'back',
    name: 'Glutes',
    clinicalName: 'Gluteus Maximus & Medius',
    description: 'Generates peak hip extension torque, lockout power and pelvic stability.',
    subKeys: ['gluteus_maximus', 'gluteus_medius'],
    parentSlug: 'glutes',
  },
  {
    id: 'hamstrings',
    view: 'back',
    name: 'Hamstrings',
    clinicalName: 'Biceps Femoris, Semitendinosus & Semimembranosus',
    description: 'Controls hip extension and knee flexion in hinges and posterior chain lifts.',
    subKeys: ['hamstrings'],
    parentSlug: 'hamstrings',
  },
  {
    id: 'gastrocnemius',
    view: 'back',
    name: 'Gastrocnemius',
    clinicalName: 'Gastrocnemius (Medial & Lateral)',
    description: 'Biarticular posterior calf muscle driving explosive plantarflexion.',
    subKeys: ['gastrocnemius'],
    parentSlug: 'calves',
  },
  {
    id: 'soleus',
    view: 'back',
    name: 'Soleus',
    clinicalName: 'Soleus & Achilles Complex',
    description: 'Deep plantarflexor supporting seated calf loads and lower-leg endurance.',
    subKeys: ['soleus'],
    parentSlug: 'calves',
  },
];

function formatCompactKg(kg: number): string {
  const val = Math.round(kg);
  if (val >= 1000) {
    return `${(val / 1000).toFixed(1)}K kg`;
  }
  return `${val.toLocaleString()} kg`;
}

function rangeToBounds(range: AnatomyModalRange): { fromMs: number | null; toMs: number | null } {
  const now = Date.now();
  const day = 86400 * 1000;
  switch (range) {
    case '7d':
      return { fromMs: now - 7 * day, toMs: now };
    case '30d':
      return { fromMs: now - 30 * day, toMs: now };
    case '3m':
      return { fromMs: now - 90 * day, toMs: now };
    case '6m':
      return { fromMs: now - 180 * day, toMs: now };
    case 'all':
    default:
      return { fromMs: null, toMs: null };
  }
}

function MuscleListMiniIcon({ itemId }: { itemId: string }) {
  // Clean compact anatomical glyph inside left sidebar card
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
      {itemId === 'chest' ? (
        <>
          <path d="M4 9c0-2 3-3 8-3s8 1 8 3v4c0 2-3 4-8 4s-8-2-8-4V9z" />
          <path d="M12 6v11" />
        </>
      ) : itemId === 'abs' || itemId === 'obliques' ? (
        <>
          <rect x="7" y="4" width="10" height="16" rx="4" />
          <line x1="12" y1="4" x2="12" y2="20" />
          <line x1="7" y1="9" x2="17" y2="9" />
          <line x1="7" y1="14" x2="17" y2="14" />
        </>
      ) : itemId === 'biceps' || itemId === 'triceps' || itemId === 'forearms' ? (
        <>
          <path d="M7 17c0-4 2-9 6-9 2.5 0 4 2 4 4.5S15 17 11.5 17H7z" />
          <path d="M7 17l-2 3" />
        </>
      ) : itemId === 'quadriceps' || itemId === 'hamstrings' || itemId === 'adductors' || itemId === 'glutes' ? (
        <>
          <path d="M8 4h8l-1.5 16h-2L12 11l-.5 9h-2L8 4z" />
        </>
      ) : itemId === 'calves_front' || itemId === 'gastrocnemius' || itemId === 'soleus' || itemId === 'tibialis_anterior' ? (
        <>
          <path d="M9 4c1 5 4 7 4 11s-2 5-3 5-1-3-1-7 0-9 0-9z" />
          <path d="M15 4c-1 5-4 7-4 11" />
        </>
      ) : (
        <>
          <path d="M6 7c2-2 10-2 12 0l-1 11H7L6 7z" />
          <path d="M12 6v12" />
        </>
      )}
    </svg>
  );
}

export function AnatomyModal({
  isOpen,
  onClose,
  onViewAllWorkouts,
  token,
  userId,
  initialDetail,
  themeMode = 'dark',
  initialSelectedSlug = null,
}: {
  isOpen: boolean;
  onClose: () => void;
  onViewAllWorkouts: () => void;
  token: string;
  userId: string;
  initialDetail: AdminUserDetailResponse;
  themeMode?: 'dark' | 'light';
  initialSelectedSlug?: string | null;
}) {
  const modalRef = useRef<HTMLDivElement | null>(null);
  const [sidebarView, setSidebarView] = useState<'front' | 'back'>(() => {
    const init = initialSelectedSlug
      ? MODAL_MUSCLE_ITEMS.find((it) => it.parentSlug === initialSelectedSlug)
      : null;
    return init?.view || 'front';
  });
  const [cameraPreset, setCameraPreset] = useState<CameraAnglePreset>(() => {
    const init = initialSelectedSlug
      ? MODAL_MUSCLE_ITEMS.find((it) => it.parentSlug === initialSelectedSlug)
      : null;
    return init?.view || 'front';
  });
  const [selectedIds, setSelectedIds] = useState<string[]>(() => {
    if (!initialSelectedSlug) return [];
    const init = MODAL_MUSCLE_ITEMS.find((it) => it.parentSlug === initialSelectedSlug);
    return init ? [init.id] : [];
  });
  const [multiSelectMode, setMultiSelectMode] = useState(false);
  const [range, setRange] = useState<AnatomyModalRange>('3m');
  const [scopedDetail, setScopedDetail] = useState<AdminUserDetailResponse>(initialDetail);
  const [loadingRange, setLoadingRange] = useState(false);
  const [closeupDataUrl, setCloseupDataUrl] = useState<string | null>(null);

  useEffect(() => {
    setScopedDetail(initialDetail);
  }, [initialDetail]);

  useEffect(() => {
    if (!isOpen) return;
    if (!initialSelectedSlug) {
      setSelectedIds([]);
      setSidebarView('front');
      setCameraPreset('front');
    } else {
      const matched = MODAL_MUSCLE_ITEMS.find((it) => it.parentSlug === initialSelectedSlug);
      if (matched) {
        setSelectedIds([matched.id]);
        setSidebarView(matched.view);
        setCameraPreset(matched.view);
      }
    }
  }, [isOpen, initialSelectedSlug]);

  // Escape key closes modal cleanly
  useEffect(() => {
    if (!isOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isOpen, onClose]);

  const handleRangeChange = useCallback(
    async (nextRange: AnatomyModalRange) => {
      setRange(nextRange);
      const cacheKey = makeCacheKey('user-detail-modal', userId, nextRange);
      const cached = getSwrCache<AdminUserDetailResponse>(cacheKey);
      if (cached) {
        setScopedDetail(cached);
        setLoadingRange(false);
      } else {
        setLoadingRange(true);
      }
      try {
        const bounds = rangeToBounds(nextRange);
        const fresh = await fetchAdminUserDetail(token, userId, {
          fromMs: bounds.fromMs,
          toMs: bounds.toMs,
          limit: 12,
          weekStartDay: 7,
        });
        setScopedDetail(fresh);
        setSwrCache(cacheKey, fresh);
      } catch (err) {
        if (err instanceof AdminAuthRevokedError) {
          onClose();
        }
      } finally {
        setLoadingRange(false);
      }
    },
    [token, userId, onClose],
  );

  const selectedItems = useMemo(() => {
    const set = new Set(selectedIds);
    return MODAL_MUSCLE_ITEMS.filter((item) => set.has(item.id));
  }, [selectedIds]);

  const selectedSubKeys = useMemo(() => {
    const keys = new Set<string>();
    for (const item of selectedItems) {
      for (const sk of item.subKeys) keys.add(sk);
    }
    return Array.from(keys);
  }, [selectedItems]);

  const handleToggleSidebarMuscle = (item: ModalMuscleItem, forceMulti = false) => {
    const isMulti = multiSelectMode || forceMulti;
    let turnedOn = true;
    setSelectedIds((prev) => {
      if (!isMulti) {
        if (prev.length === 1 && prev[0] === item.id) {
          turnedOn = false;
          return [];
        }
        return [item.id];
      }
      if (prev.includes(item.id)) {
        turnedOn = false;
        return prev.filter((x) => x !== item.id);
      }
      return [...prev, item.id];
    });
    if (turnedOn) {
      if (item.view !== sidebarView) {
        setSidebarView(item.view);
      }
      setCameraPreset(item.view);
    }
  };

  const handleSelect3DMesh = useCallback(
    (muscle: MuscleSelectionInfo | null, opts?: { multiKey?: boolean }) => {
      if (!muscle) {
        setSelectedIds([]);
        return;
      }
      const matchedItem =
        MODAL_MUSCLE_ITEMS.find((it) => it.subKeys.includes(muscle.subKey)) ||
        MODAL_MUSCLE_ITEMS.find((it) => it.parentSlug === muscle.muscleSlug);
      if (!matchedItem) return;

      const isMulti = multiSelectMode || Boolean(opts?.multiKey);
      let selecting = true;
      setSelectedIds((prev) => {
        if (!isMulti) {
          if (prev.length === 1 && prev[0] === matchedItem.id) {
            selecting = false;
            return [];
          }
          return [matchedItem.id];
        }
        if (prev.includes(matchedItem.id)) {
          selecting = false;
          return prev.filter((x) => x !== matchedItem.id);
        }
        return [...prev, matchedItem.id];
      });
      if (selecting) {
        setSidebarView(matchedItem.view);
      }
    },
    [multiSelectMode],
  );

  const handleFullscreen = () => {
    const el = modalRef.current;
    if (!el) return;
    if (document.fullscreenElement) {
      void document.exitFullscreen().catch(() => {});
    } else if (el.requestFullscreen) {
      void el.requestFullscreen().catch(() => {});
    }
  };

  // Aggregate real DB workout metrics strictly across selected subKeys
  const muscleStats = useMemo(() => {
    const wa = scopedDetail.workoutAnalytics;
    const bySub = wa.muscleBreakdownBySubKey || {};
    const bySlug = wa.muscleBreakdownBySlug || {};

    let totalVolumeKg = 0;
    let totalSets = 0;
    let totalTimedSeconds = 0;
    const dayVolMap = new Map<string, number>();
    const workoutMap = new Map<
      string,
      {
        workoutId: string;
        name: string;
        startedAtMs: number;
        dateKey: string;
        volumeKg: number;
        completedSets: number;
        timedSeconds: number;
      }
    >();
    const exerciseMap = new Map<
      string,
      {
        exerciseName: string;
        role: string;
        completedSets: number;
        volumeKg: number;
        timedSeconds: number;
        maxWeightKg: number;
      }
    >();

    const mergeExercises = (
      list?: Array<{
        exerciseName: string;
        role: string;
        completedSets: number;
        volumeKg: number;
        timedSeconds: number;
        maxWeightKg: number;
      }>,
    ) => {
      for (const ex of list || []) {
        const key = `${ex.exerciseName}::${ex.role}`;
        const prev = exerciseMap.get(key);
        if (prev) {
          prev.completedSets += ex.completedSets || 0;
          prev.volumeKg += ex.volumeKg || 0;
          prev.timedSeconds += ex.timedSeconds || 0;
          prev.maxWeightKg = Math.max(prev.maxWeightKg, ex.maxWeightKg || 0);
        } else {
          exerciseMap.set(key, {
            exerciseName: ex.exerciseName,
            role: ex.role,
            completedSets: ex.completedSets || 0,
            volumeKg: ex.volumeKg || 0,
            timedSeconds: ex.timedSeconds || 0,
            maxWeightKg: ex.maxWeightKg || 0,
          });
        }
      }
    };

    if (selectedItems.length === 0) {
      totalVolumeKg = wa.totalVolumeKg || 0;
      totalSets = wa.totalCompletedSets || 0;
      totalTimedSeconds = wa.totalTimedDurationSeconds || 0;
      for (const pt of wa.volumeTrend || []) {
        dayVolMap.set(pt.dateKey, (dayVolMap.get(pt.dateKey) || 0) + (pt.volumeKg || 0));
      }
      for (const w of wa.workouts || []) {
        workoutMap.set(w.id, {
          workoutId: w.id,
          name: w.name,
          startedAtMs: w.startedAtMs,
          dateKey: new Date(w.startedAtMs).toISOString().slice(0, 10),
          volumeKg: w.volumeKg || 0,
          completedSets: w.completedSetCount || 0,
          timedSeconds: w.timedSeconds || 0,
        });
      }
      for (const ex of wa.exerciseBreakdown || []) {
        exerciseMap.set(`${ex.exerciseName}::primary`, {
          exerciseName: ex.exerciseName,
          role: 'primary',
          completedSets: ex.completedSets || 0,
          volumeKg: ex.totalVolumeKg || 0,
          timedSeconds: ex.totalTimedSeconds || 0,
          maxWeightKg: ex.maxWeightKg || 0,
        });
      }
    } else {
      // Prefer exact subKey attribution; fall back cleanly to parent slug when historical payload lacks subKey map
      const usedSubKeys = selectedSubKeys.some((k) => Boolean(bySub[k]));
      if (usedSubKeys) {
        for (const sk of selectedSubKeys) {
          const entry = bySub[sk];
          if (!entry) continue;
          totalVolumeKg += entry.totalVolumeKg || 0;
          totalSets += entry.completedSets || 0;
          totalTimedSeconds += entry.timedSeconds || 0;
          for (const s of entry.sessions || []) {
            dayVolMap.set(s.dateKey, (dayVolMap.get(s.dateKey) || 0) + (s.volumeKg || 0));
          }
          for (const w of entry.recentWorkouts || []) {
            const prev = workoutMap.get(w.workoutId);
            if (prev) {
              prev.volumeKg += w.volumeKg || 0;
              prev.completedSets += w.completedSets || 0;
            } else {
              workoutMap.set(w.workoutId, { ...w });
            }
          }
          mergeExercises(entry.topExercises);
        }
      } else {
        const seenSlugs = new Set<string>();
        for (const item of selectedItems) {
          if (seenSlugs.has(item.parentSlug)) continue;
          seenSlugs.add(item.parentSlug);
          const entry = bySlug[item.parentSlug];
          if (!entry) continue;
          totalVolumeKg += entry.totalVolumeKg || 0;
          totalSets += entry.completedSets || 0;
          totalTimedSeconds += entry.timedSeconds || 0;
          for (const s of entry.sessions || []) {
            dayVolMap.set(s.dateKey, (dayVolMap.get(s.dateKey) || 0) + (s.volumeKg || 0));
          }
          for (const w of entry.recentWorkouts || []) {
            const prev = workoutMap.get(w.workoutId);
            if (!prev) workoutMap.set(w.workoutId, { ...w });
          }
          mergeExercises(entry.topExercises);
        }
      }
    }

    const sessions = Array.from(dayVolMap.entries())
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([dateKey, volumeKg]) => ({
        label: dateKey.slice(5),
        value: volumeKg,
        meta: `${dateKey}`,
      }));

    const recentWorkouts = Array.from(workoutMap.values())
      .sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0))
      .slice(0, 5);

    const topExercises = Array.from(exerciseMap.values())
      .sort((a, b) => {
        if (a.role === 'primary' && b.role !== 'primary') return -1;
        if (b.role === 'primary' && a.role !== 'primary') return 1;
        return b.completedSets - a.completedSets || b.volumeKg - a.volumeKg;
      })
      .slice(0, 6);

    // Compare second half of sessions vs first half strictly from real logged sessions
    let deltaPct: number | null = null;
    if (sessions.length >= 2) {
      const mid = Math.floor(sessions.length / 2);
      const prevSum = sessions.slice(0, mid).reduce((s, p) => s + p.value, 0);
      const currSum = sessions.slice(mid).reduce((s, p) => s + p.value, 0);
      if (prevSum > 0) {
        deltaPct = Math.round(((currSum - prevSum) / prevSum) * 100);
      }
    }

    const overallVol = Math.max(1, wa.totalVolumeKg || 0);
    const volumeSharePct =
      selectedItems.length === 0
        ? totalVolumeKg > 0
          ? 100
          : 0
        : totalVolumeKg > 0
        ? Math.min(100, Math.round((totalVolumeKg / overallVol) * 100))
        : 0;

    return {
      totalVolumeKg,
      totalSets,
      totalTimedSeconds,
      sessions,
      recentWorkouts,
      topExercises,
      deltaPct,
      volumeSharePct,
    };
  }, [scopedDetail, selectedItems, selectedSubKeys]);

  if (!isOpen) return null;

  const ov = scopedDetail.overview;
  const wa = scopedDetail.workoutAnalytics;
  const gender: 'male' | 'female' =
    ov.fitnessProfile?.gender === 'female' || ov.settings?.bodyModel === 'female'
      ? 'female'
      : 'male';

  const visibleSidebarItems = MODAL_MUSCLE_ITEMS.filter((item) => item.view === sidebarView);
  const primaryItem = selectedItems[0] || null;
  const displayTitle =
    selectedItems.length === 0
      ? 'Full Body Overview'
      : selectedItems.length === 1
      ? primaryItem!.name
      : `${primaryItem!.name} + ${selectedItems.length - 1} more`;
  const displayClinical =
    selectedItems.length === 0
      ? 'All Tracked Muscle Groups'
      : selectedItems.length === 1
      ? primaryItem!.clinicalName
      : selectedItems.map((i) => i.name).join(' · ');
  const displayDescription =
    selectedItems.length === 0
      ? 'Tap any muscle on the 3D body or left menu to inspect why it is activated. Tap again to return to normal view.'
      : selectedItems.length === 1
      ? primaryItem!.description
      : `Combined training analytics across ${selectedItems.map((i) => i.name).join(', ')}.`;

  // Progress ring percentage: normalized progression or body volume share (capped 0..100)
  const ringPct =
    muscleStats.deltaPct !== null
      ? Math.max(12, Math.min(100, Math.abs(muscleStats.deltaPct) + 35))
      : Math.max(muscleStats.volumeSharePct, muscleStats.totalVolumeKg > 0 ? 28 : 0);
  const ringCircumference = 2 * Math.PI * 24;
  const ringOffset = ringCircumference * (1 - ringPct / 100);

  return (
    <div
      className="anatomy-modal-backdrop"
      role="dialog"
      aria-modal="true"
      aria-label="3D Anatomy Explorer"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div ref={modalRef} className="anatomy-modal-frame">
        {/* Top Modal Header */}
        <header className="anatomy-modal-header">
          <div className="anatomy-modal-title-group">
            <div className="anatomy-cube-badge" aria-hidden="true">
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                <path d="M12 2l8.5 5v10L12 22l-8.5-5V7L12 2z" />
                <path d="M12 22V12M20.5 7L12 12 3.5 7" />
              </svg>
            </div>
            <div>
              <h2 className="anatomy-modal-title">3D Anatomy</h2>
              <div className="anatomy-modal-sub">
                Explore your body in 3D · {ov.displayName}
              </div>
            </div>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <button
              type="button"
              className={`nav-pill ${multiSelectMode ? 'active' : ''}`}
              onClick={() => setMultiSelectMode((m) => !m)}
              title="Toggle selecting multiple muscles simultaneously"
            >
              {multiSelectMode ? `Multi-Select (${selectedItems.length})` : 'Multi-Select'}
            </button>
            {selectedItems.length > 0 && (
              <button
                type="button"
                className="nav-pill"
                onClick={() => setSelectedIds([])}
              >
                Clear ({selectedItems.length})
              </button>
            )}
            <button
              type="button"
              className="modal-close-x"
              aria-label="Close 3D Anatomy modal"
              onClick={onClose}
            >
              ✕
            </button>
          </div>
        </header>

        {/* Main 3-Column Body */}
        <div className="anatomy-modal-body">
          {/* LEFT SIDEBAR: Front View / Back View Toggle + All 20 Selectable Muscles + Tip Card */}
          <aside className="anatomy-modal-sidebar">
            <div className="modal-view-toggle" role="tablist" aria-label="Anatomy side filter">
              <button
                type="button"
                role="tab"
                aria-selected={sidebarView === 'front'}
                className={`modal-view-btn ${sidebarView === 'front' ? 'active' : ''}`}
                onClick={() => {
                  setSidebarView('front');
                  setCameraPreset('front');
                }}
              >
                Front View
              </button>
              <button
                type="button"
                role="tab"
                aria-selected={sidebarView === 'back'}
                className={`modal-view-btn ${sidebarView === 'back' ? 'active' : ''}`}
                onClick={() => {
                  setSidebarView('back');
                  setCameraPreset('back');
                }}
              >
                Back View
              </button>
            </div>

            <div className="modal-muscle-scroll" role="listbox" aria-label="Selectable muscle groups">
              {visibleSidebarItems.map((item) => {
                const isSelected = selectedIds.includes(item.id);
                return (
                  <button
                    key={item.id}
                    type="button"
                    role="option"
                    aria-selected={isSelected}
                    className={`modal-muscle-row ${isSelected ? 'active' : ''}`}
                    onClick={(e) =>
                      handleToggleSidebarMuscle(item, e.ctrlKey || e.metaKey || e.shiftKey)
                    }
                  >
                    <span className="modal-muscle-icon">
                      <MuscleListMiniIcon itemId={item.id} />
                    </span>
                    <span className="modal-muscle-name">{item.name}</span>
                    <span className="modal-muscle-chevron" aria-hidden="true">
                      &gt;
                    </span>
                  </button>
                );
              })}
            </div>

            <div className="modal-tip-card">
              <div className="modal-tip-title">
                <span aria-hidden="true">💡</span>
                <strong>Tip</strong>
              </div>
              <p className="modal-tip-text">
                Click any muscle to inspect why it is activated; click again to return to normal view.
              </p>
              <p className="modal-tip-text">
                Bodies adapted from Z-Anatomy and BodyParts3D, CC BY-SA 4.0.{' '}
                <a href="/anatomy/NOTICE.txt" target="_blank" rel="noreferrer">
                  Credits
                </a>
              </p>
            </div>
          </aside>

          {/* CENTER STAGE: Real Three.js 3D Muscular Figure */}
          <section className="anatomy-modal-center" aria-label="Interactive 3D Anatomy Viewer">
            <Suspense
              fallback={
                <div className="anatomy-stage" style={{ height: '100%' }}>
                  <div className="anatomy-progressive-fallback">
                    <span className="anatomy-fallback-badge">Loading 3D Muscular Anatomy...</span>
                  </div>
                </div>
              }
            >
              <LazyAnatomy3DCanvas
                gender={gender}
                profile={wa.anatomyProfile}
                themeMode={themeMode}
                selectedSubKeys={selectedSubKeys}
                selectedMuscleSlug={primaryItem ? primaryItem.parentSlug : null}
                cameraPreset={cameraPreset}
                onCameraPresetChange={setCameraPreset}
                onSelectMuscle={handleSelect3DMesh}
                onToggleFullscreen={handleFullscreen}
                onCaptureCloseup={setCloseupDataUrl}
                showAngleBar
                showRotationBadge
                height="100%"
              />
            </Suspense>
          </section>

          {/* RIGHT INFORMATION PANEL: Real Workout Statistics & Why Muscle Activated */}
          <aside className="anatomy-modal-right">
            {/* 1. Selected Muscle Close-Up & Identity */}
            <div className="modal-info-card">
              <div className="modal-identity-grid">
                <div className="modal-closeup-frame">
                  {selectedItems.length > 0 && closeupDataUrl ? (
                    <img
                      src={closeupDataUrl}
                      alt={`${displayTitle} 3D close-up`}
                      className="modal-closeup-img"
                    />
                  ) : (
                    <div className="modal-closeup-placeholder">
                      <MuscleListMiniIcon itemId={primaryItem ? primaryItem.id : 'chest'} />
                    </div>
                  )}
                </div>
                <div style={{ minWidth: 0 }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
                    <h3 className="modal-muscle-heading">{displayTitle}</h3>
                    {selectedItems.length > 0 && (
                      <span
                        className={`status-badge ${muscleStats.totalSets > 0 ? 'active' : 'inactive'}`}
                        style={{ fontSize: 10, padding: '2px 7px' }}
                      >
                        {muscleStats.totalSets > 0 ? 'Activated' : 'Untrained'}
                      </span>
                    )}
                  </div>
                  <div className="modal-muscle-clinical">{displayClinical}</div>
                  <p className="modal-muscle-desc">{displayDescription}</p>
                </div>
              </div>
            </div>

            {/* 2. Why Activated — Exercises & Activities */}
            <div className="modal-info-card">
              <div className="section-header-row" style={{ marginBottom: 8 }}>
                <strong style={{ fontSize: 13 }}>
                  {selectedItems.length === 0 ? 'Top Training Exercises' : 'Why Activated · Activities'}
                </strong>
                <span className="text-xs text-muted">
                  {muscleStats.totalSets} set(s)
                </span>
              </div>
              {muscleStats.topExercises.length === 0 ? (
                <div className="chart-empty-box" style={{ height: 56, fontSize: 11 }}>
                  No exercises targeted {displayTitle.toLowerCase()} in this window.
                </div>
              ) : (
                <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                  {muscleStats.topExercises.slice(0, 4).map((ex) => (
                    <div key={`${ex.exerciseName}-${ex.role}`} className="modal-activity-reason-row">
                      <div style={{ minWidth: 0, flex: 1 }}>
                        <div className="modal-activity-name">{ex.exerciseName}</div>
                        <div className="text-xs text-muted">
                          {ex.completedSets} sets
                          {ex.volumeKg > 0
                            ? ` · ${ex.volumeKg.toLocaleString()} kg`
                            : ex.timedSeconds > 0
                            ? ` · ${ex.timedSeconds}s hold`
                            : ''}
                          {ex.maxWeightKg > 0 ? ` · Max ${ex.maxWeightKg} kg` : ''}
                        </div>
                      </div>
                      <span className={`modal-role-pill ${ex.role === 'secondary' ? 'secondary' : 'primary'}`}>
                        {ex.role === 'secondary' ? 'Secondary' : 'Primary'}
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* 3. Training Volume + Progress */}
            <div className="modal-info-card">
              <div className="section-header-row" style={{ marginBottom: 6 }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                  <span style={{ color: '#8b5cf6', fontWeight: 900 }}>|||</span>
                  <strong style={{ fontSize: 13 }}>Training Volume</strong>
                </div>
                <select
                  aria-label="Training volume time range"
                  className="select"
                  style={{ padding: '4px 8px', fontSize: 11 }}
                  value={range}
                  onChange={(e) => void handleRangeChange(e.target.value as AnatomyModalRange)}
                >
                  <option value="7d">Last 7 Days</option>
                  <option value="30d">Last 30 Days</option>
                  <option value="3m">Last 3 Months</option>
                  <option value="6m">Last 6 Months</option>
                  <option value="all">All Time</option>
                </select>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 10, marginBottom: 6 }}>
                <div>
                  <div style={{ display: 'flex', alignItems: 'baseline', gap: 8 }}>
                    <span style={{ fontSize: 24, fontWeight: 900 }}>
                      {loadingRange ? '...' : formatCompactKg(muscleStats.totalVolumeKg)}
                    </span>
                    {muscleStats.deltaPct !== null && (
                      <span
                        style={{
                          fontSize: 12,
                          fontWeight: 700,
                          color: muscleStats.deltaPct >= 0 ? '#22c55e' : '#f87171',
                        }}
                      >
                        {muscleStats.deltaPct >= 0
                          ? `↑ +${muscleStats.deltaPct}%`
                          : `↓ ${muscleStats.deltaPct}%`}
                      </span>
                    )}
                  </div>
                  <div className="text-xs text-muted">
                    {muscleStats.deltaPct !== null
                      ? 'Progress vs previous sessions'
                      : `${muscleStats.volumeSharePct}% share of total volume`}
                  </div>
                </div>

                <svg width="52" height="52" viewBox="0 0 64 64" aria-hidden="true" style={{ flexShrink: 0 }}>
                  <defs>
                    <linearGradient id="modalProgRing" x1="0" y1="0" x2="1" y2="1">
                      <stop offset="0%" stopColor="#8b5cf6" />
                      <stop offset="100%" stopColor="#38bdf8" />
                    </linearGradient>
                  </defs>
                  <circle
                    cx="32"
                    cy="32"
                    r="24"
                    fill="none"
                    stroke="rgba(148, 163, 184, 0.16)"
                    strokeWidth="6"
                  />
                  <circle
                    cx="32"
                    cy="32"
                    r="24"
                    fill="none"
                    stroke="url(#modalProgRing)"
                    strokeWidth="6"
                    strokeLinecap="round"
                    strokeDasharray={ringCircumference}
                    strokeDashoffset={ringOffset}
                    transform="rotate(-90 32 32)"
                  />
                  <rect x="24" y="32" width="4" height="8" rx="1.5" fill="#8b5cf6" />
                  <rect x="30" y="27" width="4" height="13" rx="1.5" fill="#6366f1" />
                  <rect x="36" y="23" width="4" height="17" rx="1.5" fill="#38bdf8" />
                </svg>
              </div>

              <SparkAreaChart
                data={muscleStats.sessions}
                color="#8b5cf6"
                secondaryColor="#3b82f6"
                height={88}
                valueSuffix=" kg"
                emptyLabel={`No ${displayTitle.toLowerCase()} sets logged in this window.`}
              />
            </div>

            {/* 4. Recent Workouts */}
            <div className="modal-info-card">
              <div className="section-header-row" style={{ marginBottom: 8 }}>
                <strong style={{ fontSize: 13 }}>Recent Workouts</strong>
                <button
                  type="button"
                  className="link-btn"
                  onClick={() => {
                    onClose();
                    onViewAllWorkouts();
                  }}
                >
                  View All -&gt;
                </button>
              </div>

              {muscleStats.recentWorkouts.length === 0 ? (
                <div className="chart-empty-box" style={{ height: 60 }}>
                  No recent completed workouts for {displayTitle}.
                </div>
              ) : (
                <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                  {muscleStats.recentWorkouts.slice(0, 3).map((w) => (
                    <div key={w.workoutId} className="modal-workout-row">
                      <div className="modal-workout-icon" aria-hidden="true">
                        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2">
                          <path d="M6 7v10M18 7v10M3 9v6M21 9v6M6 12h12" />
                        </svg>
                      </div>
                      <div style={{ flex: 1, minWidth: 0 }}>
                        <div
                          style={{
                            fontWeight: 700,
                            fontSize: 12,
                            whiteSpace: 'nowrap',
                            overflow: 'hidden',
                            textOverflow: 'ellipsis',
                          }}
                        >
                          {w.name}
                        </div>
                        <div className="text-xs text-muted">
                          {new Date(w.startedAtMs || Date.parse(w.dateKey)).toLocaleDateString('en-US', {
                            month: 'short',
                            day: 'numeric',
                            year: 'numeric',
                          })}
                        </div>
                      </div>
                      <strong style={{ fontSize: 12, whiteSpace: 'nowrap' }}>
                        {formatCompactKg(w.volumeKg)}
                      </strong>
                      <span className="modal-workout-check" aria-hidden="true">
                        ✓
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </aside>
        </div>
      </div>
    </div>
  );
}
