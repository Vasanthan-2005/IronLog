import { Suspense, lazy, useEffect, useMemo, useState } from 'react';
import { AdminUserDetailResponse, fetchAdminUserDetail } from '../api';
import { HoloCard } from './HoloCard';
import {
  AnimatedMetric,
  BarComparisonChart,
  ConsistencyHeatmap,
  ExerciseStrengthChart,
  PrTimelineCard,
  SparkAreaChart,
} from './TelemetryCharts';

const LazyAnatomy3DCanvas = lazy(() =>
  import('./Anatomy3DCanvas').then((m) => ({ default: m.Anatomy3DCanvas })),
);

type DateRangePreset = '7d' | '30d' | '90d' | 'all' | 'custom';
type PerformanceMetricKey = 'volumeKg' | 'completedSets' | 'repsWorkload' | 'timedSeconds';

function formatDateTime(ms: number | null | undefined) {
  if (!ms) return '—';
  return new Date(ms).toLocaleString(undefined, {
    month: 'short',
    day: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  });
}

function fmtMm(mm?: number | null) {
  if (mm == null) return '—';
  return `${(mm / 10).toFixed(1)} cm`;
}

function fmtKg(grams?: number | null) {
  if (grams == null) return '—';
  return `${(grams / 1000).toFixed(1)} kg`;
}

export function UserDetailPage({
  token,
  userId,
  themeMode,
  onBack,
}: {
  token: string;
  userId: string;
  themeMode: 'dark' | 'light';
  onBack: () => void;
}) {
  const [rangePreset, setRangePreset] = useState<DateRangePreset>('30d');
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');
  const [workoutsPage, setWorkoutsPage] = useState(1);
  const [nutritionPage, setNutritionPage] = useState(1);
  const [anatomyScope, setAnatomyScope] = useState<'weekly' | 'range'>('range');
  const [selectedMuscle, setSelectedMuscle] = useState<{
    subKey: string;
    label: string;
    slug?: string;
  } | null>(null);
  const [comparisonPeriod, setComparisonPeriod] = useState<'weekly' | 'monthly' | 'yearly'>('weekly');
  const [perfMetric, setPerfMetric] = useState<PerformanceMetricKey>('volumeKg');

  const [detail, setDetail] = useState<AdminUserDetailResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const dateBounds = useMemo(() => {
    const now = Date.now();
    if (rangePreset === '7d') return { fromMs: now - 7 * 86400 * 1000, toMs: now };
    if (rangePreset === '30d') return { fromMs: now - 30 * 86400 * 1000, toMs: now };
    if (rangePreset === '90d') return { fromMs: now - 90 * 86400 * 1000, toMs: now };
    if (rangePreset === 'custom') {
      const f = fromDate ? Date.parse(`${fromDate}T00:00:00Z`) : null;
      const t = toDate ? Date.parse(`${toDate}T23:59:59Z`) : null;
      return {
        fromMs: f && Number.isFinite(f) ? f : null,
        toMs: t && Number.isFinite(t) ? t : null,
      };
    }
    return { fromMs: null, toMs: null };
  }, [rangePreset, fromDate, toDate]);

  useEffect(() => {
    setSelectedMuscle(null);
    setWorkoutsPage(1);
    setNutritionPage(1);
    setAnatomyScope('range');
  }, [userId]);

  useEffect(() => {
    let cancelled = false;
    setLoading(true);
    setError(null);
    fetchAdminUserDetail(token, userId, {
      fromMs: dateBounds.fromMs,
      toMs: dateBounds.toMs,
      workoutsPage,
      nutritionPage,
      limit: 10,
    })
      .then((res) => {
        if (!cancelled) setDetail(res);
      })
      .catch((err) => {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : 'Failed to load athlete profile.');
        }
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [token, userId, dateBounds.fromMs, dateBounds.toMs, workoutsPage, nutritionPage]);

  const effectiveBodyModel: 'male' | 'female' =
    detail?.overview.fitnessProfile?.gender === 'female' ||
    detail?.overview.settings?.bodyModel === 'female'
      ? 'female'
      : 'male';

  const activeProfile = detail
    ? anatomyScope === 'weekly'
      ? detail.workoutAnalytics.weeklyAnatomyProfile
      : detail.workoutAnalytics.anatomyProfile
    : null;

  const hasRangeMuscles =
    (detail?.workoutAnalytics.anatomyProfile?.muscleDistribution?.length || 0) > 0;
  const hasWeeklyMuscles =
    (detail?.workoutAnalytics.weeklyAnatomyProfile?.muscleDistribution?.length || 0) > 0;

  const handlePresetClick = (preset: DateRangePreset) => {
    setRangePreset(preset);
    setWorkoutsPage(1);
    setNutritionPage(1);
    setAnatomyScope(preset === '7d' ? 'weekly' : 'range');
  };

  if (loading && !detail) {
    return (
      <HoloCard>
        <div className="chart-empty-box" style={{ height: 220 }}>
          Loading athlete 3D anatomy &amp; performance telemetry...
        </div>
      </HoloCard>
    );
  }

  if (error && !detail) {
    return (
      <div className="stack-gap">
        <button type="button" className="btn btn-secondary" onClick={onBack}>
          ← Back to Athletes
        </button>
        <div className="alert-error">{error}</div>
      </div>
    );
  }

  if (!detail) return null;

  const { overview: ov, workoutAnalytics: wa, nutritionAnalytics: na } = detail;
  const meas = ov.latestMeasurement;

  const comparisonData =
    comparisonPeriod === 'weekly'
      ? (wa.weeklyComparisons || []).map((w) => ({
          label: w.label,
          value: w.volumeKg,
          meta: `${w.workouts} workouts · ${w.completedSets} sets`,
        }))
      : comparisonPeriod === 'monthly'
      ? (wa.monthlyComparisons || []).map((m) => ({
          label: m.label,
          value: m.volumeKg,
          meta: `${m.workouts} workouts · ${m.completedSets} sets`,
        }))
      : (wa.yearlyComparisons || []).map((y) => ({
          label: y.label,
          value: y.volumeKg,
          meta: `${y.workouts} workouts · ${y.completedSets} sets`,
        }));

  const perfSeries = wa.volumeTrend.map((v) => ({
    label: v.dateKey.slice(5),
    value: Number(v[perfMetric]) || 0,
    meta: `${v.volumeKg} kg · ${v.completedSets || 0} sets · ${v.repsWorkload} reps`,
  }));

  const perfSuffix =
    perfMetric === 'volumeKg'
      ? ' kg'
      : perfMetric === 'completedSets'
      ? ' sets'
      : perfMetric === 'repsWorkload'
      ? ' reps'
      : ' s';

  const calorieTrend = na.dailyTrends.map((d) => ({
    label: d.dateKey.slice(5),
    value: Math.round(d.totalCaloriesKcal),
    meta: `P ${Math.round(d.totalProteinGrams)}g · C ${Math.round(d.totalCarbsGrams)}g · F ${Math.round(d.totalFatGrams)}g`,
  }));

  const macroTotals = na.dailyTrends.reduce(
    (acc, d) => ({
      p: acc.p + (d.totalProteinGrams || 0),
      c: acc.c + (d.totalCarbsGrams || 0),
      f: acc.f + (d.totalFatGrams || 0),
    }),
    { p: 0, c: 0, f: 0 },
  );

  const muscleDist = activeProfile?.muscleDistribution || [];

  return (
    <div className="stack-gap-lg">
      <div className="page-header-row">
        <div className="row-wrap" style={{ alignItems: 'center' }}>
          <button type="button" className="btn btn-secondary" onClick={onBack}>
            ← Athletes
          </button>
          <div>
            <div className="eyebrow">ATHLETE BIOMECHANICS &amp; WORKLOAD PROFILE</div>
            <h2 className="page-title" style={{ marginTop: 2 }}>
              {ov.displayName}{' '}
              <span
                className={`badge ${
                  ov.accountStatus === 'disabled' ? 'badge-warn' : 'badge-active'
                }`}
                style={{ verticalAlign: 'middle' }}
              >
                {ov.accountStatus || 'active'}
              </span>
            </h2>
            <div className="text-xs text-muted">
              {ov.email} · ID: <code>{ov.userId}</code> · Last Sync:{' '}
              {formatDateTime(ov.lastSyncAtMs)}
            </div>
          </div>
        </div>

        <div className="row-wrap">
          {(['7d', '30d', '90d', 'all', 'custom'] as DateRangePreset[]).map((preset) => (
            <button
              key={preset}
              type="button"
              className={`nav-pill ${rangePreset === preset ? 'active' : ''}`}
              onClick={() => handlePresetClick(preset)}
            >
              {preset === '7d'
                ? '7 Days'
                : preset === '30d'
                ? '30 Days'
                : preset === '90d'
                ? '90 Days'
                : preset === 'all'
                ? 'All Time'
                : 'Custom'}
            </button>
          ))}
        </div>
      </div>

      {rangePreset === 'custom' && (
        <HoloCard>
          <div className="row-wrap" style={{ alignItems: 'center' }}>
            <label className="text-xs text-muted">From</label>
            <input
              type="date"
              className="input"
              style={{ width: 170 }}
              value={fromDate}
              onChange={(e) => {
                setFromDate(e.target.value);
                setWorkoutsPage(1);
                setNutritionPage(1);
              }}
            />
            <label className="text-xs text-muted">To</label>
            <input
              type="date"
              className="input"
              style={{ width: 170 }}
              value={toDate}
              onChange={(e) => {
                setToDate(e.target.value);
                setWorkoutsPage(1);
                setNutritionPage(1);
              }}
            />
          </div>
        </HoloCard>
      )}

      <div className="user-detail-layout">
        {/* LEFT COLUMN: PROMINENT INTERACTIVE 3D HUMAN ANATOMY */}
        <div className="user-detail-anatomy-col">
          <HoloCard corners style={{ padding: 14 }}>
            <div className="section-head" style={{ marginBottom: 10 }}>
              <div>
                <div className="card-title">Interactive 3D Muscle Anatomy</div>
                <div className="text-xs text-muted">
                  Hover or tap any muscle group for stimulus volume &amp; set telemetry
                </div>
              </div>
              <div className="row-wrap">
                <button
                  type="button"
                  className={`nav-pill ${anatomyScope === 'range' ? 'active' : ''}`}
                  style={{ fontSize: 11, padding: '4px 10px' }}
                  onClick={() => setAnatomyScope('range')}
                >
                  Selected Range
                </button>
                <button
                  type="button"
                  className={`nav-pill ${anatomyScope === 'weekly' ? 'active' : ''}`}
                  style={{ fontSize: 11, padding: '4px 10px' }}
                  onClick={() => setAnatomyScope('weekly')}
                >
                  This Week
                </button>
                <span className="badge badge-cyan" style={{ textTransform: 'capitalize' }}>
                  Profile Rig: {effectiveBodyModel}
                </span>
              </div>
            </div>

            {anatomyScope === 'weekly' && !hasWeeklyMuscles && hasRangeMuscles && (
              <div className="inline-hint-banner">
                <span>No workouts logged in the current calendar week.</span>
                <button
                  type="button"
                  className="btn btn-secondary btn-xs"
                  onClick={() => setAnatomyScope('range')}
                >
                  View Selected Range Muscles
                </button>
              </div>
            )}

            <Suspense
              fallback={
                <div className="anatomy-stage">
                  <div className="anatomy-overlay-center">Preparing 3D anatomy viewer...</div>
                </div>
              }
            >
              <LazyAnatomy3DCanvas
                bodyModel={effectiveBodyModel}
                profile={activeProfile}
                themeMode={themeMode}
                selectedSubKey={selectedMuscle?.subKey || null}
                onSelectMuscle={(subKey, label, slug) => {
                  if (!subKey) {
                    setSelectedMuscle(null);
                  } else {
                    setSelectedMuscle({
                      subKey,
                      label: label || subKey.replace(/_/g, ' '),
                      slug,
                    });
                  }
                }}
                hasWorkoutDataInRange={wa.totalCompletedWorkouts > 0}
                rangeEmptyHint={
                  anatomyScope === 'weekly' && hasRangeMuscles
                    ? 'No workouts this week — switch to Selected Range.'
                    : 'No completed workouts exist in this range.'
                }
                onSwitchAllTime={() => {
                  if (anatomyScope === 'weekly' && hasRangeMuscles) {
                    setAnatomyScope('range');
                  } else {
                    handlePresetClick('all');
                  }
                }}
              />
            </Suspense>

            <div className="heat-legend-row">
              <span>Anatomy Stimulus Key:</span>
              <span className="heat-legend-item">
                <span className="legend-dot" style={{ background: themeMode === 'dark' ? '#5c4c4b' : '#d6cbc2' }} />
                Untrained
              </span>
              <span className="heat-legend-item">
                <span className="legend-dot" style={{ background: '#fcd34d' }} />
                Low (Yellow/Orange)
              </span>
              <span className="heat-legend-item">
                <span className="legend-dot" style={{ background: '#fb923c' }} />
                Moderate (Orange)
              </span>
              <span className="heat-legend-item">
                <span className="legend-dot" style={{ background: '#ef4444' }} />
                High (Red)
              </span>
            </div>

            {muscleDist.length > 0 && (
              <div className="stack-gap" style={{ marginTop: 12 }}>
                <div className="text-xs text-muted" style={{ fontWeight: 700, letterSpacing: '0.06em' }}>
                  TOP ACTIVATED MUSCLES ({anatomyScope === 'weekly' ? 'THIS WEEK' : rangePreset.toUpperCase()})
                </div>
                {muscleDist.slice(0, 6).map((m) => (
                  <div
                    key={m.muscleSlug}
                    className="clickable-muscle-row"
                    onClick={() =>
                      setSelectedMuscle({
                        subKey: m.muscleSlug,
                        label: m.muscleSlug,
                        slug: m.muscleSlug,
                      })
                    }
                  >
                    <div className="kv-row" style={{ fontSize: 12.5, marginBottom: 4 }}>
                      <span style={{ textTransform: 'capitalize', fontWeight: 700 }}>
                        {m.muscleSlug}
                      </span>
                      <span className="text-muted">
                        {m.completedSets} sets · {m.volumeKg.toLocaleString()} kg ·{' '}
                        {Math.round(m.intensity * 100)}%
                      </span>
                    </div>
                    <div className="muscle-bar-track">
                      <div
                        className="muscle-bar-fill"
                        style={{ width: `${Math.max(8, Math.round(m.intensity * 100))}%` }}
                      />
                    </div>
                  </div>
                ))}
              </div>
            )}
          </HoloCard>
        </div>

        {/* RIGHT COLUMN: PROFILE, WORKOUT STATS, 6 INTERACTIVE CHARTS & LOGS */}
        <div className="stack-gap-lg">
          {/* Athlete Profile & Measurements */}
          <div className="kpi-grid">
            <HoloCard>
              <div className="metric-label">Completed Sessions</div>
              <div className="metric-value">
                <AnimatedMetric value={wa.totalCompletedWorkouts} />
              </div>
              <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                {wa.workoutsPerWeek}/wk avg · {detail.activityAnalytics.activeDaysCount} active days
              </div>
            </HoloCard>

            <HoloCard>
              <div className="metric-label">Training Volume</div>
              <div className="metric-value" style={{ color: 'var(--accent-ember)' }}>
                <AnimatedMetric value={wa.totalVolumeKg} suffix="kg" />
              </div>
              <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                Current week: {wa.currentWeekVolumeKg.toLocaleString()} kg
              </div>
            </HoloCard>

            <HoloCard>
              <div className="metric-label">Bodyweight &amp; Timed Work</div>
              <div className="metric-value" style={{ color: 'var(--accent-cyan)' }}>
                <AnimatedMetric value={wa.totalRepsWorkload} suffix="reps" />
              </div>
              <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                {wa.totalTimedDurationSeconds}s isometric / timed holds
              </div>
            </HoloCard>

            <HoloCard>
              <div className="metric-label">Daily Calorie Avg</div>
              <div className="metric-value">
                <AnimatedMetric value={na.avgDailyCalories} suffix="kcal" />
              </div>
              <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                {na.totalFoodEntries} logged food items
              </div>
            </HoloCard>
          </div>

          {/* Athlete Biometrics & Targets */}
          <HoloCard>
            <div className="section-head">
              <div>
                <div className="card-title">Athlete Biometrics &amp; Body Composition</div>
                <div className="text-xs text-muted">
                  Height, bodyweight progression, waist/chest/limb telemetry
                </div>
              </div>
              <span className="badge badge-cyan">Registered {formatDateTime(ov.registeredAtMs)}</span>
            </div>
            <div className="biometric-grid">
              <div className="bio-cell">
                <span className="text-xs text-muted">Bodyweight</span>
                <strong>{fmtKg(meas?.bodyWeightGrams ?? ov.fitnessProfile.currentWeightGrams)}</strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">Target Weight</span>
                <strong>{fmtKg(ov.fitnessProfile.targetWeightGrams)}</strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">Height</span>
                <strong>
                  {ov.fitnessProfile.heightMm ? `${(ov.fitnessProfile.heightMm / 10).toFixed(0)} cm` : '—'}
                </strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">Body Fat %</span>
                <strong>
                  {meas?.bodyFatBasisPoints != null
                    ? `${(meas.bodyFatBasisPoints / 100).toFixed(1)}%`
                    : '—'}
                </strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">Chest</span>
                <strong>{fmtMm(meas?.chestMm)}</strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">Waist</span>
                <strong>{fmtMm(meas?.waistMm)}</strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">L / R Biceps</span>
                <strong>
                  {fmtMm(meas?.leftBicepsMm)} / {fmtMm(meas?.rightBicepsMm)}
                </strong>
              </div>
              <div className="bio-cell">
                <span className="text-xs text-muted">Macro Target</span>
                <strong>
                  {ov.nutritionTargets?.caloriesKcal || 2200} kcal ({ov.nutritionTargets?.proteinGrams || 140}P)
                </strong>
              </div>
            </div>
          </HoloCard>

          {/* 1. Workout Consistency Heatmap & 2. Weekly/Monthly Volume Comparisons */}
          <div className="chart-grid">
            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Workout Consistency Calendar</div>
                  <div className="text-xs text-muted">84-day training adherence &amp; daily intensity</div>
                </div>
                <span className="badge badge-active">Consistency</span>
              </div>
              <ConsistencyHeatmap days={wa.consistencyHeatmap || []} />
            </HoloCard>

            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Volume Comparison ({comparisonPeriod})</div>
                  <div className="text-xs text-muted">Total tonnage across completed sessions</div>
                </div>
                <div className="segment-group">
                  <button
                    type="button"
                    className={`nav-pill ${comparisonPeriod === 'weekly' ? 'active' : ''}`}
                    style={{ fontSize: 11, padding: '4px 9px' }}
                    onClick={() => setComparisonPeriod('weekly')}
                  >
                    Weekly
                  </button>
                  <button
                    type="button"
                    className={`nav-pill ${comparisonPeriod === 'monthly' ? 'active' : ''}`}
                    style={{ fontSize: 11, padding: '4px 9px' }}
                    onClick={() => setComparisonPeriod('monthly')}
                  >
                    Monthly
                  </button>
                  <button
                    type="button"
                    className={`nav-pill ${comparisonPeriod === 'yearly' ? 'active' : ''}`}
                    style={{ fontSize: 11, padding: '4px 9px' }}
                    onClick={() => setComparisonPeriod('yearly')}
                  >
                    Yearly
                  </button>
                </div>
              </div>
              <BarComparisonChart
                data={comparisonData}
                color="#ff6b35"
                secondaryColor="#38bdf8"
                valueSuffix=" kg"
              />
            </HoloCard>
          </div>

          {/* 3. Muscle Group Distribution Bar Chart & 4. Strength / Est 1RM Progression */}
          <div className="chart-grid">
            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Muscle Group Volume Distribution</div>
                  <div className="text-xs text-muted">Volume load (kg) by anatomical muscle group</div>
                </div>
                <span className="badge badge-cyan">Biomechanics</span>
              </div>
              <BarComparisonChart
                data={(wa.anatomyProfile?.muscleDistribution || []).map((m) => ({
                  label: m.muscleSlug.slice(0, 8),
                  value: m.volumeKg > 0 ? m.volumeKg : m.completedSets,
                  meta: `${m.completedSets} sets · ${Math.round(m.intensity * 100)}% stimulus`,
                }))}
                color="#e11d48"
                secondaryColor="#f59e0b"
                emptyLabel="No trained muscles recorded in selected range."
              />
            </HoloCard>

            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Strength Progression &amp; Est. 1RM</div>
                  <div className="text-xs text-muted">Top lift &amp; Epley 1RM trends per exercise</div>
                </div>
                <span className="badge badge-active">Strength</span>
              </div>
              <ExerciseStrengthChart exercises={wa.strengthProgression || []} />
            </HoloCard>
          </div>

          {/* 5. Workout Performance Over Time & 6. Personal Records Timeline */}
          <div className="chart-grid">
            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Workout Performance Trend</div>
                  <div className="text-xs text-muted">Switch metric between Volume, Sets, Reps &amp; Hold Time</div>
                </div>
                <div className="segment-group">
                  {([
                    ['volumeKg', 'Vol'],
                    ['completedSets', 'Sets'],
                    ['repsWorkload', 'Reps'],
                    ['timedSeconds', 'Hold'],
                  ] as Array<[PerformanceMetricKey, string]>).map(([k, lbl]) => (
                    <button
                      key={k}
                      type="button"
                      className={`nav-pill ${perfMetric === k ? 'active' : ''}`}
                      style={{ fontSize: 11, padding: '3px 8px' }}
                      onClick={() => setPerfMetric(k)}
                    >
                      {lbl}
                    </button>
                  ))}
                </div>
              </div>
              <SparkAreaChart data={perfSeries} color="#38bdf8" valueSuffix={perfSuffix} />
            </HoloCard>

            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Personal Records (PR) Timeline</div>
                  <div className="text-xs text-muted">Chronological weight, rep &amp; isometric duration PRs</div>
                </div>
                <span className="badge badge-warn">{(wa.prTimeline || []).length} PRs</span>
              </div>
              <PrTimelineCard items={wa.prTimeline || []} />
            </HoloCard>
          </div>

          {/* Exercise Breakdown Table */}
          <HoloCard>
            <div className="section-head">
              <div>
                <div className="card-title">Exercise Performance Ledger</div>
                <div className="text-xs text-muted">
                  All exercises logged in selected range with max load, est. 1RM &amp; hold times
                </div>
              </div>
            </div>
            {wa.exerciseBreakdown.length === 0 ? (
              <div className="chart-empty-box" style={{ height: 100 }}>
                No exercises recorded in this date window.
              </div>
            ) : (
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr>
                      <th>Exercise</th>
                      <th>Muscle</th>
                      <th>Sessions</th>
                      <th>Sets</th>
                      <th>Max Load</th>
                      <th>Est. 1RM</th>
                      <th>Volume / Hold</th>
                    </tr>
                  </thead>
                  <tbody>
                    {wa.exerciseBreakdown.slice(0, 15).map((ex) => (
                      <tr key={ex.exerciseName}>
                        <td style={{ fontWeight: 700 }}>{ex.exerciseName}</td>
                        <td style={{ textTransform: 'capitalize' }}>
                          {ex.primaryMuscleSlug || 'general'}
                        </td>
                        <td>{ex.sessions}</td>
                        <td>{ex.completedSets}</td>
                        <td>{ex.maxWeightKg > 0 ? `${ex.maxWeightKg} kg` : '—'}</td>
                        <td>
                          {(ex.estimatedOneRepMaxKg || 0) > 0
                            ? `${ex.estimatedOneRepMaxKg} kg`
                            : '—'}
                        </td>
                        <td>
                          {ex.exerciseType === 'duration'
                            ? `${ex.totalTimedSeconds}s (${ex.bestDurationSeconds || ex.totalTimedSeconds}s PR)`
                            : `${ex.totalVolumeKg.toLocaleString()} kg (${ex.totalReps} reps)`}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </HoloCard>

          {/* Nutrition & Food Trends + Paginated History */}
          <HoloCard>
            <div className="section-head">
              <div>
                <div className="card-title">Nutrition &amp; Daily Macro Consumption</div>
                <div className="text-xs text-muted">
                  Totals in range — Protein {Math.round(macroTotals.p)}g · Carbs{' '}
                  {Math.round(macroTotals.c)}g · Fat {Math.round(macroTotals.f)}g
                </div>
              </div>
              <span className="badge badge-active">{na.totalCalories.toLocaleString()} kcal</span>
            </div>
            <SparkAreaChart
              data={calorieTrend}
              color="#22c55e"
              valueSuffix=" kcal"
              emptyLabel="No nutrition summaries recorded in selected range."
            />
          </HoloCard>

          <div className="chart-grid">
            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Workout History</div>
                  <div className="text-xs text-muted">Completed sessions ({wa.pagination.total})</div>
                </div>
              </div>
              {wa.workouts.length === 0 ? (
                <div className="chart-empty-box" style={{ height: 110 }}>
                  No workouts logged in range.
                </div>
              ) : (
                <>
                  <div className="table-wrap">
                    <table>
                      <thead>
                        <tr>
                          <th>Workout</th>
                          <th>Date</th>
                          <th>Sets</th>
                          <th>Volume</th>
                        </tr>
                      </thead>
                      <tbody>
                        {wa.workouts.map((w) => (
                          <tr key={w.id}>
                            <td style={{ fontWeight: 700 }}>
                              {w.name}
                              {(w.warmupMinutes || w.cooldownMinutes) ? (
                                <div className="text-xs text-muted">
                                  {w.warmupMinutes ? `Warm-up ${w.warmupMinutes}m ` : ''}
                                  {w.cooldownMinutes ? `Cool-down ${w.cooldownMinutes}m` : ''}
                                </div>
                              ) : null}
                            </td>
                            <td className="text-muted">{formatDateTime(w.startedAtMs)}</td>
                            <td>{w.completedSetCount}</td>
                            <td>
                              {w.volumeKg > 0
                                ? `${w.volumeKg.toLocaleString()} kg`
                                : w.timedSeconds > 0
                                ? `${w.timedSeconds}s`
                                : `${w.repsWorkload} reps`}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                  <div className="pagination-bar">
                    <span className="text-xs text-muted">
                      Page {wa.pagination.page}/{wa.pagination.totalPages}
                    </span>
                    <div className="row-wrap">
                      <button
                        type="button"
                        className="btn btn-secondary btn-xs"
                        disabled={workoutsPage <= 1}
                        onClick={() => setWorkoutsPage((p) => Math.max(1, p - 1))}
                      >
                        Prev
                      </button>
                      <button
                        type="button"
                        className="btn btn-secondary btn-xs"
                        disabled={workoutsPage >= wa.pagination.totalPages}
                        onClick={() => setWorkoutsPage((p) => p + 1)}
                      >
                        Next
                      </button>
                    </div>
                  </div>
                </>
              )}
            </HoloCard>

            <HoloCard>
              <div className="section-head">
                <div>
                  <div className="card-title">Food Log History</div>
                  <div className="text-xs text-muted">Entries ({na.pagination.total})</div>
                </div>
              </div>
              {na.entries.length === 0 ? (
                <div className="chart-empty-box" style={{ height: 110 }}>
                  No food entries logged in range.
                </div>
              ) : (
                <>
                  <div className="table-wrap">
                    <table>
                      <thead>
                        <tr>
                          <th>Food</th>
                          <th>Date</th>
                          <th>Macros</th>
                          <th>Kcal</th>
                        </tr>
                      </thead>
                      <tbody>
                        {na.entries.map((f) => (
                          <tr key={f.id}>
                            <td style={{ fontWeight: 700 }}>{f.foodName}</td>
                            <td className="text-muted">{f.loggedDateKey}</td>
                            <td className="text-xs text-muted">
                              P{Math.round(f.proteinGrams)} C{Math.round(f.carbsGrams)} F
                              {Math.round(f.fatGrams)}
                            </td>
                            <td style={{ fontWeight: 700 }}>{Math.round(f.caloriesKcal)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                  <div className="pagination-bar">
                    <span className="text-xs text-muted">
                      Page {na.pagination.page}/{na.pagination.totalPages}
                    </span>
                    <div className="row-wrap">
                      <button
                        type="button"
                        className="btn btn-secondary btn-xs"
                        disabled={nutritionPage <= 1}
                        onClick={() => setNutritionPage((p) => Math.max(1, p - 1))}
                      >
                        Prev
                      </button>
                      <button
                        type="button"
                        className="btn btn-secondary btn-xs"
                        disabled={nutritionPage >= na.pagination.totalPages}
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
        </div>
      </div>
    </div>
  );
}
