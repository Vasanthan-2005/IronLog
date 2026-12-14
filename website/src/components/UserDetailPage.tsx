import React, { lazy, Suspense, useCallback, useEffect, useMemo, useState } from 'react';
import {
  ArrowLeft,
  ChevronDown,
  ChevronRight,
  Dumbbell,
  Flame,
  Sparkles,
  Trophy,
  Utensils,
} from 'lucide-react';
import {
  AdminAuthRevokedError,
  AdminUserDetailResponse,
  fetchAdminUserDetail,
} from '../api';
import { getSwrCache, makeCacheKey, setSwrCache } from '../swrCache';
import { preloadAnatomyAssets } from '../utils/anatomyAssets';
import { HoloCard } from './HoloCard';
import {
  BarComparisonChart,
  ConsistencyHeatmap,
  ExerciseStrengthChart,
  PrTimelineCard,
  SparkAreaChart,
} from './TelemetryCharts';
import type { MuscleSelectionInfo } from './Anatomy3DCanvas';

const LazyAnatomy3DCanvas = lazy(() =>
  import('./Anatomy3DCanvas').then((m) => ({ default: m.Anatomy3DCanvas })),
);
const LazyAnatomyModal = lazy(() =>
  import('./AnatomyModal').then((m) => ({ default: m.AnatomyModal })),
);

type DateRangePreset = '7d' | '30d' | '3m' | '6m' | '12m' | 'all' | 'custom';
type ProfileTab =
  | 'overview'
  | 'workouts'
  | 'body'
  | 'muscle_volume'
  | 'progress'
  | 'prs'
  | 'achievements'
  | 'nutrition'
  | 'reports';

const MUSCLE_CATALOG: Array<{
  slug: string;
  label: string;
  clinicalName: string;
  primaryFunction: string;
}> = [
  {
    slug: 'chest',
    label: 'Chest',
    clinicalName: 'Pectoralis Major & Minor',
    primaryFunction: 'Horizontal adduction, pushing movements, and humeral flexion',
  },
  {
    slug: 'back',
    label: 'Back',
    clinicalName: 'Latissimus Dorsi, Trapezius & Erectors',
    primaryFunction: 'Vertical/horizontal pulling, scapular retraction & spinal stability',
  },
  {
    slug: 'shoulders',
    label: 'Shoulders',
    clinicalName: 'Anterior, Lateral & Posterior Deltoids',
    primaryFunction: 'Overhead pressing, abduction, and glenohumeral stabilization',
  },
  {
    slug: 'biceps',
    label: 'Biceps',
    clinicalName: 'Biceps Brachii & Brachialis',
    primaryFunction: 'Elbow flexion and forearm supination',
  },
  {
    slug: 'triceps',
    label: 'Triceps',
    clinicalName: 'Triceps Brachii (Long, Lateral & Medial)',
    primaryFunction: 'Elbow extension and lockout strength',
  },
  {
    slug: 'forearms',
    label: 'Forearms',
    clinicalName: 'Brachioradialis, Flexors & Extensors',
    primaryFunction: 'Grip stabilization, wrist flexion and radial control',
  },
  {
    slug: 'quadriceps',
    label: 'Quadriceps',
    clinicalName: 'Rectus Femoris & Vastus Group',
    primaryFunction: 'Knee extension, squatting and explosive lower-body drive',
  },
  {
    slug: 'hamstrings',
    label: 'Hamstrings',
    clinicalName: 'Biceps Femoris & Semitendinosus',
    primaryFunction: 'Hip hinge extension and knee flexion',
  },
  {
    slug: 'glutes',
    label: 'Glutes',
    clinicalName: 'Gluteus Maximus & Medius',
    primaryFunction: 'Hip extension, pelvic stability and power transfer',
  },
  {
    slug: 'calves',
    label: 'Calves',
    clinicalName: 'Gastrocnemius & Soleus',
    primaryFunction: 'Ankle plantarflexion and propulsion',
  },
  {
    slug: 'core',
    label: 'Core',
    clinicalName: 'Rectus Abdominis & Obliques',
    primaryFunction: 'Trunk stabilization, bracing and anti-rotation control',
  },
];

function computePresetBounds(preset: DateRangePreset): { fromMs: number | null; toMs: number | null } {
  const now = Date.now();
  const day = 86400 * 1000;
  switch (preset) {
    case '7d':
      return { fromMs: now - 7 * day, toMs: now };
    case '30d':
      return { fromMs: now - 30 * day, toMs: now };
    case '3m':
      return { fromMs: now - 90 * day, toMs: now };
    case '6m':
      return { fromMs: now - 180 * day, toMs: now };
    case '12m':
      return { fromMs: now - 365 * day, toMs: now };
    case 'all':
    default:
      return { fromMs: null, toMs: null };
  }
}

function calcAge(dobMs?: number | null): string | null {
  if (!dobMs) return null;
  const diffYears = Math.floor((Date.now() - dobMs) / (365.25 * 86400 * 1000));
  if (diffYears <= 0 || diffYears > 120) return null;
  return `${diffYears}`;
}

export function UserDetailPage({
  token,
  userId,
  themeMode,
  anatomyModalTrigger = 0,
  onBack,
  onAuthExpired,
}: {
  token: string;
  userId: string;
  themeMode: 'dark' | 'light';
  anatomyModalTrigger?: number;
  onBack: () => void;
  onAuthExpired: () => void;
}) {
  const [detail, setDetail] = useState<AdminUserDetailResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [activeTab, setActiveTab] = useState<ProfileTab>('overview');
  const [preset, setPreset] = useState<DateRangePreset>('3m');
  const [customStart, setCustomStart] = useState('');
  const [customEnd, setCustomEnd] = useState('');
  const [workoutsPage, setWorkoutsPage] = useState(1);
  const [nutritionPage, setNutritionPage] = useState(1);
  const [anatomyScope, setAnatomyScope] = useState<'range' | 'week'>('range');
  const [selectedMuscle, setSelectedMuscle] = useState<MuscleSelectionInfo | null>(null);
  const [selectedSlug, setSelectedSlug] = useState<string | null>(null);
  const [expandedWorkoutId, setExpandedWorkoutId] = useState<string | null>(null);
  const [anatomyModalOpen, setAnatomyModalOpen] = useState<boolean>(anatomyModalTrigger > 0);

  const handleCanvasMuscleSelect = useCallback(
    (m: MuscleSelectionInfo | null) => {
      if (!m) {
        setSelectedMuscle(null);
        setSelectedSlug(null);
        return;
      }
      const isSameSelection =
        (selectedMuscle && selectedMuscle.subKey === m.subKey) ||
        (!selectedMuscle && selectedSlug === m.muscleSlug);
      if (isSameSelection) {
        setSelectedMuscle(null);
        setSelectedSlug(null);
      } else {
        setSelectedMuscle(m);
        setSelectedSlug(m.muscleSlug);
      }
    },
    [selectedMuscle, selectedSlug],
  );

  useEffect(() => {
    if (anatomyModalTrigger > 0) {
      setAnatomyModalOpen(true);
    }
  }, [anatomyModalTrigger]);

  const load = useCallback(async () => {
    const cacheKey = makeCacheKey(
      'user-detail',
      userId,
      preset,
      customStart,
      customEnd,
      workoutsPage,
      nutritionPage,
    );
    const cached = getSwrCache<AdminUserDetailResponse>(cacheKey);
    if (cached) {
      setDetail(cached);
      setLoading(false);
    } else {
      setLoading(true);
    }
    setError('');
    try {
      let fromMs: number | null = null;
      let toMs: number | null = null;
      if (preset === 'custom') {
        if (customStart) {
          const parsed = Date.parse(`${customStart}T00:00:00Z`);
          if (Number.isFinite(parsed)) fromMs = parsed;
        }
        if (customEnd) {
          const parsed = Date.parse(`${customEnd}T23:59:59Z`);
          if (Number.isFinite(parsed)) toMs = parsed;
        }
      } else {
        const b = computePresetBounds(preset);
        fromMs = b.fromMs;
        toMs = b.toMs;
      }

      const res = await fetchAdminUserDetail(token, userId, {
        fromMs,
        toMs,
        workoutsPage,
        nutritionPage,
        limit: 12,
        weekStartDay: 7,
      });
      setDetail(res);
      setSwrCache(cacheKey, res);
      if (preset !== 'custom' && workoutsPage === 1 && nutritionPage === 1) {
        setSwrCache(makeCacheKey('user-detail-modal', userId, preset), res);
      }
      const g =
        res.overview.fitnessProfile?.gender === 'female' ||
        res.overview.settings?.bodyModel === 'female'
          ? 'female'
          : 'male';
      preloadAnatomyAssets(g);
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        onAuthExpired();
        return;
      }
      if (!cached) {
        setError(err instanceof Error ? err.message : 'Unable to load athlete telemetry.');
      }
    } finally {
      setLoading(false);
    }
  }, [token, userId, preset, customStart, customEnd, workoutsPage, nutritionPage, onAuthExpired]);

  useEffect(() => {
    void load();
  }, [load]);

  const activeAnatomy = useMemo(() => {
    if (!detail) return null;
    return anatomyScope === 'week'
      ? detail.workoutAnalytics.weeklyAnatomyProfile
      : detail.workoutAnalytics.anatomyProfile;
  }, [detail, anatomyScope]);

  // Aggregate Muscle Groups matching Panel 4 ("Chest", "Back", "Legs", "Shoulders", "Arms", "Core")
  const groupedMuscles = useMemo(() => {
    const vol: Record<string, number> = {};
    for (const item of activeAnatomy?.muscleDistribution || []) {
      vol[item.muscleSlug] = Number(item.volumeKg) || 0;
    }
    const legsVol =
      (vol.quadriceps || 0) +
      (vol.hamstrings || 0) +
      (vol.glutes || 0) +
      (vol.calves || 0);
    const armsVol =
      (vol.biceps || 0) +
      (vol.triceps || 0) +
      (vol.forearms || 0);

    const groups = [
      { label: 'Chest', slug: 'chest', volumeKg: vol.chest || 0 },
      { label: 'Back', slug: 'back', volumeKg: vol.back || 0 },
      { label: 'Legs', slug: 'quadriceps', volumeKg: legsVol },
      { label: 'Shoulders', slug: 'shoulders', volumeKg: vol.shoulders || 0 },
      { label: 'Arms', slug: 'biceps', volumeKg: armsVol },
      { label: 'Core', slug: 'core', volumeKg: vol.core || 0 },
    ];
    const peak = Math.max(...groups.map((g) => g.volumeKg), 1);
    return groups.map((g) => ({
      ...g,
      pct: Math.round((g.volumeKg / peak) * 100),
    }));
  }, [activeAnatomy]);

  if (loading && !detail) {
    return (
      <div className="glass-card" style={{ padding: 48, textAlign: 'center' }}>
        Loading athlete profile, workouts, and 3D anatomy...
      </div>
    );
  }

  if (!detail) {
    return (
      <div className="glass-card" style={{ padding: 32 }}>
        <button type="button" className="link-btn" onClick={onBack}>
          &lt;- Back to Users
        </button>
        <p style={{ color: '#fca5a5', marginTop: 12 }}>{error || 'User profile unavailable.'}</p>
      </div>
    );
  }

  const ov = detail.overview;
  const wa = detail.workoutAnalytics;
  const na = detail.nutritionAnalytics;
  const aa = detail.activityAnalytics;

  const gender: 'male' | 'female' =
    ov.fitnessProfile?.gender === 'female' || ov.settings?.bodyModel === 'female'
      ? 'female'
      : 'male';

  const latestWeightKg =
    ov.latestMeasurement?.bodyWeightGrams != null
      ? Math.round((ov.latestMeasurement.bodyWeightGrams / 1000) * 10) / 10
      : ov.fitnessProfile?.currentWeightGrams != null
      ? Math.round((ov.fitnessProfile.currentWeightGrams / 1000) * 10) / 10
      : null;

  const ageStr = calcAge((ov.fitnessProfile as { dobMs?: number } | undefined)?.dobMs);
  const weeklyGoal = ov.fitnessProfile?.weeklyWorkoutGoal;

  // Volume trend & delta percentage calculated strictly from actual logged workouts
  const volumeChartData = (wa.volumeTrend || []).map((p) => ({
    label: p.dateKey.slice(5),
    value: p.volumeKg,
    meta: `${p.completedSets || 0} sets`,
  }));
  const firstVol = volumeChartData[0]?.value || 0;
  const lastVol = volumeChartData[volumeChartData.length - 1]?.value || 0;
  const progressDeltaPct =
    volumeChartData.length >= 2 && firstVol > 0
      ? Math.round(((lastVol - firstVol) / firstVol) * 100)
      : null;

  const weightTrendData = [...(ov.bodyMeasurements || [])]
    .filter((m) => m.bodyWeightGrams != null)
    .reverse()
    .map((m) => ({
      label: new Date(m.measuredAtMs).toISOString().slice(5, 10),
      value: Math.round(((m.bodyWeightGrams || 0) / 1000) * 10) / 10,
      meta: 'Recorded body weight',
    }));

  const currentExplorerCatalog = selectedSlug
    ? MUSCLE_CATALOG.find((m) => m.slug === selectedSlug) || null
    : null;
  const activeSubBreakdown =
    selectedMuscle?.subKey && wa.muscleBreakdownBySubKey?.[selectedMuscle.subKey]
      ? wa.muscleBreakdownBySubKey[selectedMuscle.subKey]
      : null;
  const currentExplorerBreakdown = activeSubBreakdown
    ? activeSubBreakdown
    : currentExplorerCatalog
    ? wa.muscleBreakdownBySlug?.[currentExplorerCatalog.slug]
    : null;
  const currentExplorerDist = currentExplorerCatalog
    ? (activeAnatomy?.muscleDistribution || []).find(
        (m) => m.muscleSlug === currentExplorerCatalog.slug,
      )
    : null;
  const currentExplorerVol = currentExplorerCatalog
    ? currentExplorerBreakdown?.totalVolumeKg ?? Math.round(currentExplorerDist?.volumeKg || 0)
    : wa.totalVolumeKg;

  return (
    <div>
      {/* Top breadcrumb */}
      <div style={{ marginBottom: 14, display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 12 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12, flexWrap: 'wrap' }}>
          <button type="button" className="link-btn" onClick={onBack} style={{ fontSize: 13 }}>
            &lt;- Back to Users
          </button>
          <button
            type="button"
            className="btn-neon-pill"
            style={{ padding: '8px 16px', fontSize: 12 }}
            onClick={() => setAnatomyModalOpen(true)}
          >
            <span>Explore 3D Anatomy</span>
          </button>
        </div>

        {/* Date range filter strip */}
        <div className="filter-pill-row">
          {(
            [
              ['7d', 'Last 7d'],
              ['30d', 'Last 30d'],
              ['3m', 'Last 3m'],
              ['6m', 'Last 6m'],
              ['12m', 'Last 12m'],
              ['all', 'All Time'],
              ['custom', 'Custom'],
            ] as const
          ).map(([id, label]) => (
            <button
              key={id}
              type="button"
              className={`nav-pill ${preset === id ? 'active' : ''}`}
              onClick={() => {
                setWorkoutsPage(1);
                setNutritionPage(1);
                setPreset(id);
              }}
            >
              {label}
            </button>
          ))}
        </div>
      </div>

      {preset === 'custom' && (
        <div className="toolbar-row" style={{ marginBottom: 14 }}>
          <input
            type="date"
            className="input"
            value={customStart}
            onChange={(e) => setCustomStart(e.target.value)}
          />
          <span className="text-muted text-xs">to</span>
          <input
            type="date"
            className="input"
            value={customEnd}
            onChange={(e) => setCustomEnd(e.target.value)}
          />
        </div>
      )}

      {/* Athlete Profile Header Banner (matching Panel 4) */}
      <div className="glass-card glass-card-glow profile-banner">
        <div className="profile-identity">
          <div className="avatar-circle avatar-lg">
            {ov.photoUrl ? (
              <img src={ov.photoUrl} alt={ov.displayName} />
            ) : (
              (ov.displayName || 'U').slice(0, 2).toUpperCase()
            )}
          </div>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
              <h1 className="page-title" style={{ fontSize: 22 }}>{ov.displayName}</h1>
              <span className={`status-badge ${ov.accountStatus === 'disabled' ? 'disabled' : 'active'}`}>
                {ov.accountStatus === 'disabled' ? 'Disabled' : 'Active'}
              </span>
            </div>
            <div className="text-xs text-muted" style={{ marginTop: 4 }}>
              {ov.email}
              {ageStr ? ` · Age ${ageStr}` : ''}
              {` · Joined ${new Date(ov.registeredAtMs).toLocaleDateString()}`}
              {weeklyGoal ? ` · Goal: ${weeklyGoal} workouts/wk` : ''}
            </div>
          </div>
        </div>

        <div className="profile-stat-boxes">
          <div className="profile-stat-box">
            <div className="profile-stat-box-label">Total Workouts</div>
            <div className="profile-stat-box-value">{wa.totalCompletedWorkouts}</div>
          </div>
          <div className="profile-stat-box">
            <div className="profile-stat-box-label">Total Volume</div>
            <div className="profile-stat-box-value">{wa.totalVolumeKg.toLocaleString()} kg</div>
          </div>
          <div className="profile-stat-box">
            <div className="profile-stat-box-label">Total PRs</div>
            <div className="profile-stat-box-value">{wa.totalPrs ?? wa.prTimeline?.length ?? 0}</div>
          </div>
          <div className="profile-stat-box">
            <div className="profile-stat-box-label">Current Weight</div>
            <div className="profile-stat-box-value">
              {latestWeightKg != null ? `${latestWeightKg} kg` : '—'}
            </div>
          </div>
        </div>
      </div>

      {/* 8 Sub-Tabs matching Section 5 & Panel 4 */}
      <div className="tabs-strip" role="tablist">
        {(
          [
            ['overview', 'Overview'],
            ['workouts', 'Workout History'],
            ['body', 'Body Analytics'],
            ['muscle_volume', 'Muscle Volume'],
            ['progress', 'Progress'],
            ['prs', 'Personal Records'],
            ['achievements', 'Achievements'],
            ['nutrition', 'Nutrition & Macros'],
            ['reports', 'Reports'],
          ] as const
        ).map(([tabId, label]) => (
          <button
            key={tabId}
            type="button"
            role="tab"
            aria-selected={activeTab === tabId}
            className={`tab-chip ${activeTab === tabId ? 'active' : ''}`}
            onClick={() => setActiveTab(tabId)}
          >
            {label}
          </button>
        ))}
      </div>

      {/* ---------------- TAB 1: OVERVIEW (Panel 4) ---------------- */}
      {activeTab === 'overview' && (
        <div className="profile-overview-grid">
          <div className="glass-card glass-card-glow">
            <div className="section-header-row">
              <div>
                <h2 className="section-title">3D Muscle Activation</h2>
                <div className="text-xs text-muted">
                  Rotate 360°, zoom, or click any muscle to inspect training volume
                </div>
              </div>
              <div className="filter-pill-row">
                <button
                  type="button"
                  className="nav-pill"
                  onClick={() => setAnatomyModalOpen(true)}
                >
                  Open Modal
                </button>
                <button
                  type="button"
                  className={`nav-pill ${anatomyScope === 'range' ? 'active' : ''}`}
                  onClick={() => setAnatomyScope('range')}
                >
                  Selected Range
                </button>
                <button
                  type="button"
                  className={`nav-pill ${anatomyScope === 'week' ? 'active' : ''}`}
                  onClick={() => setAnatomyScope('week')}
                >
                  This Week
                </button>
              </div>
            </div>

            <div className="anatomy-split-card">
              <Suspense
                fallback={
                  <div className="anatomy-stage" style={{ height: 470 }}>
                    <div className="anatomy-progressive-fallback">
                      <span className="anatomy-fallback-badge">Preparing 3D anatomy view...</span>
                    </div>
                  </div>
                }
              >
                <LazyAnatomy3DCanvas
                  gender={gender}
                  profile={activeAnatomy}
                  themeMode={themeMode}
                  selectedSubKey={selectedMuscle?.subKey || null}
                  selectedMuscleSlug={selectedSlug}
                  compactHud
                  height={470}
                  onSelectMuscle={handleCanvasMuscleSelect}
                />
              </Suspense>

              <div className="anatomy-split-sidebar">
                {currentExplorerCatalog ? (
                  <div className="modal-info-card" style={{ marginBottom: 12, padding: '12px 14px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
                      <div>
                        <strong style={{ fontSize: 14 }}>
                          {selectedMuscle?.label || currentExplorerCatalog.label}
                        </strong>
                        <div className="text-xs text-muted">
                          {currentExplorerVol.toLocaleString()} kg · {currentExplorerBreakdown?.completedSets || 0} sets
                        </div>
                      </div>
                      <button
                        type="button"
                        className="nav-pill"
                        style={{ padding: '4px 8px', fontSize: 11 }}
                        onClick={() => {
                          setSelectedMuscle(null);
                          setSelectedSlug(null);
                        }}
                      >
                        Clear
                      </button>
                    </div>
                    {(currentExplorerBreakdown?.topExercises || []).length > 0 ? (
                      <div style={{ display: 'flex', flexDirection: 'column', gap: 5, marginTop: 8 }}>
                        <div className="text-xs text-muted" style={{ fontWeight: 700 }}>
                          Why activated:
                        </div>
                        {currentExplorerBreakdown!.topExercises.slice(0, 3).map((ex) => (
                          <div key={`${ex.exerciseName}-${ex.role}`} className="modal-activity-reason-row">
                            <span className="modal-activity-name">{ex.exerciseName}</span>
                            <span className={`modal-role-pill ${ex.role === 'secondary' ? 'secondary' : 'primary'}`}>
                              {ex.role === 'secondary' ? 'Secondary' : 'Primary'} · {ex.completedSets}s
                            </span>
                          </div>
                        ))}
                      </div>
                    ) : (
                      <div className="text-xs text-muted" style={{ marginTop: 6 }}>
                        No sets activated this muscle in range.
                      </div>
                    )}
                  </div>
                ) : (
                  <div className="text-xs text-muted" style={{ marginBottom: 10 }}>
                    Tap any muscle on the 3D body to see why it is activated.
                  </div>
                )}

                <h3 className="section-title" style={{ marginBottom: 10 }}>Muscle Groups</h3>
                <div className="muscle-bars-list">
                  {groupedMuscles.map((grp) => (
                    <button
                      key={grp.label}
                      type="button"
                      className={`muscle-bar-btn ${selectedSlug === grp.slug ? 'active' : ''}`}
                      onClick={() => {
                        if (selectedSlug === grp.slug && !selectedMuscle) {
                          setSelectedSlug(null);
                        } else {
                          setSelectedSlug(grp.slug);
                          setSelectedMuscle(null);
                        }
                      }}
                    >
                      <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 13 }}>
                        <strong>{grp.label}</strong>
                        <span className="text-muted">{grp.pct}%</span>
                      </div>
                      <div className="muscle-bar-track">
                        <div className="muscle-bar-fill" style={{ width: `${Math.max(4, grp.pct)}%` }} />
                      </div>
                      <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                        {grp.volumeKg.toLocaleString()} kg logged
                      </div>
                    </button>
                  ))}
                </div>
              </div>
            </div>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
            <div className="glass-card glass-card-glow">
              <div className="section-header-row">
                <div>
                  <h2 className="section-title">Progress Overview</h2>
                  <div className="text-xs text-muted">
                    {wa.workoutsPerWeek} workouts / week · {wa.currentWeekWorkouts} sessions this week
                  </div>
                </div>
                {progressDeltaPct !== null && (
                  <span className={`status-badge ${progressDeltaPct >= 0 ? 'active' : 'inactive'}`}>
                    {progressDeltaPct >= 0 ? `+${progressDeltaPct}%` : `${progressDeltaPct}%`}
                  </span>
                )}
              </div>
              <SparkAreaChart
                data={volumeChartData}
                color="#8b5cf6"
                secondaryColor="#38bdf8"
                valueSuffix=" kg"
                height={195}
                emptyLabel="No completed workouts with weighted sets in this range yet."
              />
            </div>

            <div className="glass-card">
              <div className="section-header-row">
                <h2 className="section-title">Recent PRs</h2>
                <button type="button" className="link-btn" onClick={() => setActiveTab('prs')}>
                  View All -&gt;
                </button>
              </div>
              <PrTimelineCard items={wa.prTimeline || []} />
            </div>
          </div>
        </div>
      )}

      {/* ---------------- TAB 2: WORKOUT HISTORY ---------------- */}
      {activeTab === 'workouts' && (
        <HoloCard glow interactive={false}>
          <div className="section-header-row">
            <div>
              <h2 className="section-title">Workout History</h2>
              <div className="text-xs text-muted">
                {wa.totalCompletedWorkouts} completed session(s) · {wa.totalCompletedSets || 0} completed sets · Click row to inspect exercises
              </div>
            </div>
          </div>
          {wa.workouts.length === 0 ? (
            <div className="chart-empty-box" style={{ height: 150 }}>
              No completed workouts recorded in selected range.
            </div>
          ) : (
            <>
              <div className="table-scroll">
                <table className="data-table">
                  <thead>
                    <tr>
                      <th style={{ width: 28 }} />
                      <th>Workout</th>
                      <th>Date</th>
                      <th>Duration</th>
                      <th>Warmup / Cool</th>
                      <th>Sets</th>
                      <th>Volume (kg)</th>
                      <th>BW Reps</th>
                      <th>Timed (s)</th>
                    </tr>
                  </thead>
                  <tbody>
                    {wa.workouts.map((w) => {
                      const isExpanded = expandedWorkoutId === w.id;
                      return (
                        <React.Fragment key={w.id}>
                          <tr
                            className="table-row-hover"
                            onClick={() => setExpandedWorkoutId(isExpanded ? null : w.id)}
                          >
                            <td className="text-muted">
                              {isExpanded ? <ChevronDown size={15} /> : <ChevronRight size={15} />}
                            </td>
                            <td style={{ fontWeight: 700 }}>{w.name}</td>
                            <td className="text-muted">
                              {new Date(w.startedAtMs).toLocaleDateString()}
                            </td>
                            <td>{Math.round((w.durationSeconds || 0) / 60)} min</td>
                            <td className="text-muted">
                              {w.warmupMinutes || 0}m / {w.cooldownMinutes || 0}m
                            </td>
                            <td>{w.completedSetCount}</td>
                            <td>{w.volumeKg.toLocaleString()} kg</td>
                            <td>{w.repsWorkload}</td>
                            <td>{w.timedSeconds}s</td>
                          </tr>
                          {isExpanded && (
                            <tr>
                              <td colSpan={9} style={{ background: 'rgba(139, 92, 246, 0.06)', padding: 14 }}>
                                {(w.exercises || []).length === 0 ? (
                                  <div className="text-xs text-muted">No exercise breakdown recorded for this session.</div>
                                ) : (
                                  <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 10 }}>
                                    {w.exercises.map((ex, idx) => (
                                      <div key={`${w.id}-ex-${idx}`} className="modal-info-card" style={{ padding: 11 }}>
                                        <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 6 }}>
                                          <Dumbbell size={14} color="#a78bfa" />
                                          <strong style={{ fontSize: 12 }}>{ex.exerciseName}</strong>
                                        </div>
                                        <div style={{ display: 'flex', flexWrap: 'wrap', gap: 5 }}>
                                          {(ex.sets || [])
                                            .filter((st) => st.isCompleted !== false)
                                            .map((st, sIdx) => {
                                              const kg = Math.round(((st.effectiveLoadGrams ?? st.weightGrams ?? 0) / 1000) * 10) / 10;
                                              const label =
                                                ex.exerciseType === 'duration'
                                                  ? `${st.durationSeconds || 0}s`
                                                  : kg > 0
                                                  ? `${kg}kg × ${st.reps || 0}`
                                                  : `${st.reps || 0} reps`;
                                              return (
                                                <span key={`${st.id}-${sIdx}`} className="status-badge active" style={{ fontSize: 10 }}>
                                                  {label}
                                                </span>
                                              );
                                            })}
                                        </div>
                                      </div>
                                    ))}
                                  </div>
                                )}
                              </td>
                            </tr>
                          )}
                        </React.Fragment>
                      );
                    })}
                  </tbody>
                </table>
              </div>
              <div className="section-header-row" style={{ marginTop: 14, marginBottom: 0 }}>
                <span className="text-xs text-muted">
                  Page {wa.pagination.page} of {wa.pagination.totalPages}
                </span>
                <div className="toolbar-row">
                  <button
                    type="button"
                    className="nav-pill"
                    disabled={wa.pagination.page <= 1}
                    onClick={() => setWorkoutsPage((p) => Math.max(1, p - 1))}
                  >
                    Previous
                  </button>
                  <button
                    type="button"
                    className="nav-pill"
                    disabled={wa.pagination.page >= wa.pagination.totalPages}
                    onClick={() => setWorkoutsPage((p) => p + 1)}
                  >
                    Next
                  </button>
                </div>
              </div>
            </>
          )}
        </HoloCard>
      )}

      {/* ---------------- TAB 3: BODY ANALYTICS ---------------- */}
      {activeTab === 'body' && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div className="kpi-grid-5">
            <div className="kpi-tile">
              <div className="kpi-value">{latestWeightKg != null ? `${latestWeightKg} kg` : '—'}</div>
              <div className="kpi-label">Latest Weight</div>
            </div>
            <div className="kpi-tile">
              <div className="kpi-value">
                {ov.fitnessProfile?.heightMm ? `${Math.round(ov.fitnessProfile.heightMm / 10)} cm` : '—'}
              </div>
              <div className="kpi-label">Height</div>
            </div>
            <div className="kpi-tile">
              <div className="kpi-value">
                {ov.latestMeasurement?.waistMm ? `${Math.round(ov.latestMeasurement.waistMm / 10)} cm` : '—'}
              </div>
              <div className="kpi-label">Waist</div>
            </div>
            <div className="kpi-tile">
              <div className="kpi-value">
                {ov.latestMeasurement?.chestMm ? `${Math.round(ov.latestMeasurement.chestMm / 10)} cm` : '—'}
              </div>
              <div className="kpi-label">Chest</div>
            </div>
            <div className="kpi-tile">
              <div className="kpi-value">
                {ov.latestMeasurement?.bodyFatBasisPoints != null
                  ? `${(ov.latestMeasurement.bodyFatBasisPoints / 100).toFixed(1)}%`
                  : '—'}
              </div>
              <div className="kpi-label">Body Fat</div>
            </div>
          </div>

          <div className="glass-card glass-card-glow">
            <div className="section-header-row">
              <h2 className="section-title">Body Weight Trend</h2>
            </div>
            <SparkAreaChart
              data={weightTrendData}
              color="#38bdf8"
              secondaryColor="#8b5cf6"
              valueSuffix=" kg"
              emptyLabel="No body weight measurements recorded in selected window."
            />
          </div>

          <div className="glass-card">
            <div className="section-header-row">
              <h2 className="section-title">Recorded Measurements ({ov.bodyMeasurements.length})</h2>
            </div>
            {ov.bodyMeasurements.length === 0 ? (
              <div className="chart-empty-box" style={{ height: 100 }}>
                No body measurements synced yet.
              </div>
            ) : (
              <div className="table-scroll">
                <table className="data-table">
                  <thead>
                    <tr>
                      <th>Date</th>
                      <th>Weight</th>
                      <th>Body Fat</th>
                      <th>Waist</th>
                      <th>Chest</th>
                      <th>Notes</th>
                    </tr>
                  </thead>
                  <tbody>
                    {ov.bodyMeasurements.map((m) => (
                      <tr key={m.id}>
                        <td>{new Date(m.measuredAtMs).toLocaleDateString()}</td>
                        <td>{m.bodyWeightGrams != null ? `${(m.bodyWeightGrams / 1000).toFixed(1)} kg` : '—'}</td>
                        <td>{m.bodyFatBasisPoints != null ? `${(m.bodyFatBasisPoints / 100).toFixed(1)}%` : '—'}</td>
                        <td>{m.waistMm != null ? `${(m.waistMm / 10).toFixed(1)} cm` : '—'}</td>
                        <td>{m.chestMm != null ? `${(m.chestMm / 10).toFixed(1)} cm` : '—'}</td>
                        <td className="text-muted">{m.notes || '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      )}

      {/* ---------------- TAB 4: MUSCLE VOLUME / 3D EXPLORER (Panel 5) ---------------- */}
      {activeTab === 'muscle_volume' && (
        <div className="muscle-explorer-layout">
          <div className="glass-card muscle-explorer-sidebar" style={{ padding: 14 }}>
            <h2 className="section-title" style={{ marginBottom: 10 }}>Muscle Explorer</h2>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
              {MUSCLE_CATALOG.map((m) => (
                <button
                  key={m.slug}
                  type="button"
                  className={`sidebar-item ${selectedSlug === m.slug ? 'active' : ''}`}
                  style={{ padding: '8px 11px', fontSize: 13 }}
                  onClick={() => {
                    if (selectedSlug === m.slug && !selectedMuscle) {
                      setSelectedSlug(null);
                    } else {
                      setSelectedSlug(m.slug);
                      setSelectedMuscle(null);
                    }
                  }}
                >
                  {m.label}
                </button>
              ))}
            </div>
          </div>

          <div className="glass-card glass-card-glow muscle-explorer-stage-card">
            <div className="section-header-row">
              <div>
                <h2 className="section-title">Interactive 3D Muscle Anatomy</h2>
                <span className="text-xs text-muted">
                  {gender === 'female' ? 'Female Model' : 'Male Model'} · Click a muscle to inspect, click again to reset
                </span>
              </div>
              <button
                type="button"
                className="btn-neon-pill"
                style={{ padding: '7px 14px', fontSize: 12 }}
                onClick={() => setAnatomyModalOpen(true)}
              >
                Open 3D Modal
              </button>
            </div>
            <Suspense
              fallback={
                <div className="anatomy-stage" style={{ height: 540 }}>
                  <div className="anatomy-progressive-fallback">
                    <span className="anatomy-fallback-badge">Loading 3D Explorer...</span>
                  </div>
                </div>
              }
            >
              <LazyAnatomy3DCanvas
                gender={gender}
                profile={activeAnatomy}
                themeMode={themeMode}
                selectedSubKey={selectedMuscle?.subKey || null}
                selectedMuscleSlug={selectedSlug}
                height={540}
                onSelectMuscle={handleCanvasMuscleSelect}
              />
            </Suspense>
          </div>

          <div className="glass-card glass-card-glow muscle-explorer-info-card">
            <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 10 }}>
              <div>
                <h2 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>
                  {selectedMuscle?.label || currentExplorerCatalog?.label || 'Full Body Overview'}
                </h2>
                <div className="text-xs text-muted" style={{ marginTop: 2 }}>
                  {currentExplorerCatalog?.clinicalName || 'Click any muscle to inspect activation source'}
                </div>
              </div>
              {currentExplorerCatalog && (
                <button
                  type="button"
                  className="nav-pill"
                  style={{ padding: '4px 9px', fontSize: 11 }}
                  onClick={() => {
                    setSelectedMuscle(null);
                    setSelectedSlug(null);
                  }}
                >
                  Reset
                </button>
              )}
            </div>

            {currentExplorerCatalog ? (
              <div
                style={{
                  padding: '10px 12px',
                  borderRadius: 12,
                  background: 'var(--bg-elevated)',
                  border: '1px solid var(--border-subtle)',
                }}
              >
                <div className="text-xs text-muted">Primary function:</div>
                <div style={{ fontSize: 13, fontWeight: 600, marginTop: 3 }}>
                  {currentExplorerCatalog.primaryFunction}
                </div>
              </div>
            ) : (
              <div
                style={{
                  padding: '10px 12px',
                  borderRadius: 12,
                  background: 'var(--bg-elevated)',
                  border: '1px solid var(--border-subtle)',
                  fontSize: 12,
                }}
              >
                Touch any highlighted muscle region on the 3D body to reveal which exercises &amp; sessions activated it. Touch again to return to normal view.
              </div>
            )}

            <div>
              <div className="text-xs text-muted">
                {currentExplorerCatalog ? 'Muscle Volume' : 'Total Workout Volume'}
              </div>
              <div style={{ fontSize: 28, fontWeight: 900, marginTop: 2 }}>
                {currentExplorerVol.toLocaleString()} kg
              </div>
              <div className="text-xs text-muted">
                {currentExplorerCatalog
                  ? `${currentExplorerBreakdown?.completedSets || 0} completed set(s)`
                  : `${wa.totalCompletedSets} total completed set(s) across ${wa.totalCompletedWorkouts} workouts`}
              </div>
            </div>

            {currentExplorerCatalog && (
              <BarComparisonChart
                data={(currentExplorerBreakdown?.sessions || []).map((s) => ({
                  label: s.dateKey.slice(5),
                  value: s.volumeKg,
                  meta: `${s.completedSets} sets`,
                }))}
                color="#8b5cf6"
                secondaryColor="#38bdf8"
                height={140}
                valueSuffix=" kg"
                emptyLabel="No sets logged targeting this muscle in range."
              />
            )}

            <div>
              <div className="text-xs text-muted" style={{ marginBottom: 6, fontWeight: 700 }}>
                {currentExplorerCatalog ? 'Why Activated · Top Exercises' : 'Most Frequent Exercises'}
              </div>
              {currentExplorerCatalog ? (
                (currentExplorerBreakdown?.topExercises || []).length > 0 ? (
                  <div className="activity-list">
                    {currentExplorerBreakdown!.topExercises.slice(0, 5).map((ex) => (
                      <div key={`${ex.exerciseName}-${ex.role}`} className="pr-timeline-row">
                        <div style={{ flex: 1, minWidth: 0 }}>
                          <div style={{ fontWeight: 700, fontSize: 12 }}>{ex.exerciseName}</div>
                          <div className="text-xs text-muted">
                            {ex.completedSets} sets
                            {ex.timedSeconds > 0 ? ` · ${ex.timedSeconds}s` : ''}
                            {ex.maxWeightKg > 0 ? ` · Max ${ex.maxWeightKg} kg` : ''}
                          </div>
                        </div>
                        <span className={`modal-role-pill ${ex.role === 'secondary' ? 'secondary' : 'primary'}`}>
                          {ex.role === 'secondary' ? 'Secondary' : 'Primary'}
                        </span>
                        <strong style={{ fontSize: 12 }}>{ex.volumeKg.toLocaleString()} kg</strong>
                      </div>
                    ))}
                  </div>
                ) : (
                  <div className="text-xs text-muted">
                    No sets activated {currentExplorerCatalog.label} in this range.
                  </div>
                )
              ) : wa.exerciseBreakdown.length > 0 ? (
                <div className="activity-list">
                  {wa.exerciseBreakdown.slice(0, 5).map((ex) => (
                    <div key={ex.exerciseName} className="pr-timeline-row">
                      <div style={{ flex: 1, minWidth: 0 }}>
                        <div style={{ fontWeight: 700, fontSize: 12 }}>{ex.exerciseName}</div>
                        <div className="text-xs text-muted">
                          Target: {ex.primaryMuscleSlug} · {ex.completedSets} sets
                        </div>
                      </div>
                      <strong style={{ fontSize: 12 }}>{ex.totalVolumeKg.toLocaleString()} kg</strong>
                    </div>
                  ))}
                </div>
              ) : (
                <div className="text-xs text-muted">No exercises logged in range.</div>
              )}
            </div>

            <button
              type="button"
              className="btn-neon-pill"
              style={{ width: '100%', marginTop: 'auto' }}
              onClick={() => setActiveTab('workouts')}
            >
              View Details -&gt;
            </button>
          </div>
        </div>
      )}

      {/* ---------------- TAB 5: PROGRESS & 1RM ---------------- */}
      {activeTab === 'progress' && (
        <div className="grid-2">
          <div className="glass-card glass-card-glow">
            <div className="section-header-row">
              <h2 className="section-title">Exercise Strength Progression (1RM)</h2>
            </div>
            <ExerciseStrengthChart exercises={wa.strengthProgression || []} />
          </div>

          <div className="glass-card">
            <div className="section-header-row">
              <h2 className="section-title">Exercise Breakdown</h2>
            </div>
            {wa.exerciseBreakdown.length === 0 ? (
              <div className="chart-empty-box" style={{ height: 180 }}>
                No completed exercises recorded yet.
              </div>
            ) : (
              <div className="table-scroll">
                <table className="data-table">
                  <thead>
                    <tr>
                      <th>Exercise</th>
                      <th>Sets</th>
                      <th>Max Weight</th>
                      <th>Est. 1RM</th>
                      <th>Volume</th>
                    </tr>
                  </thead>
                  <tbody>
                    {wa.exerciseBreakdown.slice(0, 12).map((ex) => (
                      <tr key={ex.exerciseName}>
                        <td style={{ fontWeight: 700 }}>{ex.exerciseName}</td>
                        <td>{ex.completedSets}</td>
                        <td>{ex.maxWeightKg} kg</td>
                        <td>{ex.estimatedOneRepMaxKg ?? '—'} kg</td>
                        <td>{ex.totalVolumeKg.toLocaleString()} kg</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      )}

      {/* ---------------- TAB 6: PERSONAL RECORDS ---------------- */}
      {activeTab === 'prs' && (
        <div className="glass-card glass-card-glow">
          <div className="section-header-row">
            <div>
              <h2 className="section-title">Personal Record Timeline</h2>
              <div className="text-xs text-muted">
                Verified breakthroughs strictly calculated across all chronological workouts
              </div>
            </div>
          </div>
          <PrTimelineCard items={wa.prTimeline || []} />
        </div>
      )}

      {/* ---------------- TAB 7: ACHIEVEMENTS ---------------- */}
      {activeTab === 'achievements' && (
        <HoloCard glow interactive={false}>
          <div className="section-header-row">
            <div>
              <h2 className="section-title">Earned Athlete Achievements</h2>
              <div className="text-xs text-muted">
                Milestones unlocked automatically from verified workout volume and frequency
              </div>
            </div>
          </div>
          {(ov.achievements || []).length === 0 ? (
            <div className="chart-empty-box" style={{ height: 140 }}>
              No milestone badges unlocked yet in this time range.
            </div>
          ) : (
            <div className="grid-2">
              {(ov.achievements || []).map((ach) => (
                <div key={ach.id} className="achievement-card-item">
                  <div className="trophy-pill">
                    <Trophy size={15} />
                  </div>
                  <div style={{ flex: 1 }}>
                    <div style={{ fontWeight: 700, fontSize: 13 }}>{ach.title}</div>
                    <div className="text-xs text-muted">
                      {ach.subtitle || 'Completed'} · {ach.dateKey}
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}
        </HoloCard>
      )}

      {/* ---------------- TAB 8: NUTRITION & MACROS ---------------- */}
      {activeTab === 'nutrition' && (() => {
        const latestDay = na.dailyTrends[na.dailyTrends.length - 1] || null;
        const avgDayCount = Math.max(1, na.dailyTrends.length);
        const avgProtein = Math.round(na.dailyTrends.reduce((s, n) => s + (n.totalProteinGrams || 0), 0) / avgDayCount);
        const avgCarbs = Math.round(na.dailyTrends.reduce((s, n) => s + (n.totalCarbsGrams || 0), 0) / avgDayCount);
        const avgFat = Math.round(na.dailyTrends.reduce((s, n) => s + (n.totalFatGrams || 0), 0) / avgDayCount);
        const tgtKcal = ov.nutritionTargets?.caloriesKcal || 2200;
        const tgtP = ov.nutritionTargets?.proteinGrams || 140;
        const tgtC = ov.nutritionTargets?.carbsGrams || 240;
        const tgtF = ov.nutritionTargets?.fatGrams || 70;
        const curKcal = latestDay ? Math.round(latestDay.totalCaloriesKcal) : na.avgDailyCalories;
        const curP = latestDay ? Math.round(latestDay.totalProteinGrams) : avgProtein;
        const curC = latestDay ? Math.round(latestDay.totalCarbsGrams) : avgCarbs;
        const curF = latestDay ? Math.round(latestDay.totalFatGrams) : avgFat;

        return (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
            <div className="macro-bars-grid">
              {[
                { label: latestDay ? `Calories (${latestDay.dateKey})` : 'Avg Daily Calories', val: curKcal, tgt: tgtKcal, unit: 'kcal', color: '#8b5cf6' },
                { label: 'Protein', val: curP, tgt: tgtP, unit: 'g', color: '#38bdf8' },
                { label: 'Carbohydrates', val: curC, tgt: tgtC, unit: 'g', color: '#22c55e' },
                { label: 'Fats', val: curF, tgt: tgtF, unit: 'g', color: '#fb923c' },
              ].map((m) => {
                const pct = Math.min(100, Math.round((m.val / Math.max(1, m.tgt)) * 100));
                return (
                  <HoloCard key={m.label} className="macro-bar-card">
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                      <span className="text-xs text-muted">{m.label}</span>
                      <span className="text-xs" style={{ color: m.color, fontWeight: 700 }}>{pct}%</span>
                    </div>
                    <div style={{ fontSize: 22, fontWeight: 900, marginTop: 6 }}>
                      {m.val.toLocaleString()} <span className="text-xs text-muted">/ {m.tgt.toLocaleString()} {m.unit}</span>
                    </div>
                    <div className="macro-progress-track">
                      <div className="macro-progress-fill" style={{ width: `${pct}%`, background: m.color }} />
                    </div>
                  </HoloCard>
                );
              })}
            </div>

            <HoloCard glow>
              <div className="section-header-row">
                <div>
                  <h2 className="section-title">Daily Calorie Intake Trend</h2>
                  <div className="text-xs text-muted">
                    Avg {na.avgDailyCalories.toLocaleString()} kcal/day · {na.totalFoodEntries} logged food items
                  </div>
                </div>
                <span className="status-badge active">
                  <Flame size={12} /> Target {tgtKcal.toLocaleString()} kcal
                </span>
              </div>
              <SparkAreaChart
                data={(na.dailyTrends || []).map((n) => ({
                  label: n.dateKey.slice(5),
                  value: n.totalCaloriesKcal,
                  meta: `P ${Math.round(n.totalProteinGrams)}g · C ${Math.round(n.totalCarbsGrams)}g · F ${Math.round(n.totalFatGrams)}g`,
                }))}
                color="#22c55e"
                secondaryColor="#38bdf8"
                valueSuffix=" kcal"
                emptyLabel="No nutrition entries logged in this window."
              />
            </HoloCard>

            <HoloCard interactive={false}>
              <div className="section-header-row">
                <div>
                  <h2 className="section-title">Meal History</h2>
                  <div className="text-xs text-muted">Synchronized daily food entries</div>
                </div>
                <span className="text-xs text-muted" style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                  <Utensils size={13} /> {na.pagination.total} entries
                </span>
              </div>
              {na.entries.length === 0 ? (
                <div className="chart-empty-box" style={{ height: 110 }}>
                  No meals logged in this range yet.
                </div>
              ) : (
                <>
                  <div className="table-scroll">
                    <table className="data-table">
                      <thead>
                        <tr>
                          <th>Food</th>
                          <th>Date</th>
                          <th>Meal</th>
                          <th>Portion</th>
                          <th>Calories</th>
                          <th>Macros (P / C / F)</th>
                        </tr>
                      </thead>
                      <tbody>
                        {na.entries.map((f) => (
                          <tr key={f.id}>
                            <td style={{ fontWeight: 700 }}>{f.foodName}</td>
                            <td className="text-muted">{f.loggedDateKey}</td>
                            <td>
                              <span className="status-badge inactive" style={{ textTransform: 'capitalize' }}>
                                {f.mealCategory}
                              </span>
                            </td>
                            <td className="text-muted">
                              {f.quantity} {f.unit}
                              {f.estimatedGrams ? ` (${Math.round(f.estimatedGrams)}g)` : ''}
                            </td>
                            <td style={{ fontWeight: 700 }}>{Math.round(f.caloriesKcal)} kcal</td>
                            <td className="text-muted">
                              P {Math.round(f.proteinGrams)}g · C {Math.round(f.carbsGrams)}g · F {Math.round(f.fatGrams)}g
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                  <div className="section-header-row" style={{ marginTop: 14, marginBottom: 0 }}>
                    <span className="text-xs text-muted">
                      Page {na.pagination.page} of {na.pagination.totalPages}
                    </span>
                    <div className="toolbar-row">
                      <button
                        type="button"
                        className="nav-pill"
                        disabled={na.pagination.page <= 1}
                        onClick={() => setNutritionPage((p) => Math.max(1, p - 1))}
                      >
                        Previous
                      </button>
                      <button
                        type="button"
                        className="nav-pill"
                        disabled={na.pagination.page >= na.pagination.totalPages}
                        onClick={() => setNutritionPage((p) => p + 1)}
                      >
                        Next
                      </button>
                    </div>
                  </div>
                </>
              )}
            </HoloCard>
          </div>
        );
      })()}

      {/* ---------------- TAB 9: REPORTS & CONSISTENCY ---------------- */}
      {activeTab === 'reports' && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <HoloCard glow>
            <div className="section-header-row">
              <h2 className="section-title">12-Week Consistency Heatmap</h2>
              <span className="text-xs text-muted">{aa.activeDaysCount} active day(s)</span>
            </div>
            <ConsistencyHeatmap days={wa.consistencyHeatmap || []} />
          </HoloCard>

          <div className="grid-2">
            <HoloCard>
              <div className="section-header-row">
                <h2 className="section-title">Monthly Volume Report</h2>
              </div>
              <BarComparisonChart
                data={(wa.monthlyComparisons || []).map((m) => ({
                  label: m.label,
                  value: m.volumeKg,
                  meta: `${m.workouts} workouts`,
                }))}
                valueSuffix=" kg"
              />
            </HoloCard>

            <HoloCard>
              <div className="section-header-row">
                <h2 className="section-title">Yearly Volume Report</h2>
              </div>
              <BarComparisonChart
                data={(wa.yearlyComparisons || []).map((y) => ({
                  label: y.label,
                  value: y.volumeKg,
                  meta: `${y.workouts} workouts · ${y.activeDays} days`,
                }))}
                color="#38bdf8"
                secondaryColor="#8b5cf6"
                valueSuffix=" kg"
              />
            </HoloCard>
          </div>
        </div>
      )}

      {anatomyModalOpen && (
        <Suspense fallback={null}>
          <LazyAnatomyModal
            isOpen={anatomyModalOpen}
            onClose={() => setAnatomyModalOpen(false)}
            onViewAllWorkouts={() => setActiveTab('workouts')}
            token={token}
            userId={userId}
            initialDetail={detail}
            themeMode={themeMode}
            initialSelectedSlug={selectedSlug}
          />
        </Suspense>
      )}
    </div>
  );
}
