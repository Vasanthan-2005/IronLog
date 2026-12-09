import { useEffect, useState } from 'react';
import { AdminUserDetailResponse, fetchAdminUserDetail } from '../api';
import { SparkAreaChart } from './TelemetryCharts';

export function UserDetailPage({
  apiBase,
  token,
  userId,
  onBack,
}: {
  apiBase: string;
  token: string;
  userId: string;
  onBack: () => void;
}) {
  const [rangePreset, setRangePreset] = useState<'7d' | '30d' | 'all' | 'custom'>('all');
  const [customFrom, setCustomFrom] = useState('');
  const [customTo, setCustomTo] = useState('');
  const [workoutsPage, setWorkoutsPage] = useState(1);
  const [nutritionPage, setNutritionPage] = useState(1);
  const [data, setData] = useState<AdminUserDetailResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    let fromMs: number | null = null;
    let toMs: number | null = null;
    const now = Date.now();
    if (rangePreset === '7d') {
      fromMs = now - 7 * 86400 * 1000;
    } else if (rangePreset === '30d') {
      fromMs = now - 30 * 86400 * 1000;
    } else if (rangePreset === 'custom') {
      if (customFrom) fromMs = Date.parse(`${customFrom}T00:00:00Z`);
      if (customTo) toMs = Date.parse(`${customTo}T23:59:59Z`);
    }

    let active = true;
    setLoading(true);
    setError('');
    fetchAdminUserDetail(apiBase, token, userId, {
      fromMs: Number.isFinite(fromMs as number) ? fromMs : null,
      toMs: Number.isFinite(toMs as number) ? toMs : null,
      workoutsPage,
      nutritionPage,
      limit: 10,
    })
      .then((res) => {
        if (active) setData(res);
      })
      .catch((err) => {
        if (active) {
          setError(err instanceof Error ? err.message : 'Failed to fetch user detail.');
        }
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [apiBase, token, userId, rangePreset, customFrom, customTo, workoutsPage, nutritionPage]);

  if (loading && !data) {
    return (
      <div className="glass-card" style={{ padding: 36, textAlign: 'center' }}>
        Loading athlete analytics...
      </div>
    );
  }

  if (error) {
    return (
      <div className="glass-card" style={{ padding: 28 }}>
        <div style={{ color: '#fca5a5', marginBottom: 12 }}>{error}</div>
        <button className="btn btn-secondary" onClick={onBack}>
          ← Back to Users
        </button>
      </div>
    );
  }

  if (!data) return null;
  const { overview, workoutAnalytics, nutritionAnalytics, activityAnalytics } = data;

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          gap: 12,
          flexWrap: 'wrap',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
          <button className="btn btn-secondary" onClick={onBack}>
            ← Back
          </button>
          <div>
            <h1 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>
              {overview.displayName}
            </h1>
            <div style={{ color: 'var(--text-secondary)', fontSize: 13 }}>
              {overview.email} · {overview.userId}
            </div>
          </div>
        </div>

        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
          {(['7d', '30d', 'all', 'custom'] as const).map((preset) => (
            <button
              key={preset}
              className={`nav-pill ${rangePreset === preset ? 'active' : ''}`}
              onClick={() => {
                setWorkoutsPage(1);
                setNutritionPage(1);
                setRangePreset(preset);
              }}
            >
              {preset === '7d'
                ? 'Last 7d'
                : preset === '30d'
                  ? 'Last 30d'
                  : preset === 'all'
                    ? 'All Time'
                    : 'Custom Range'}
            </button>
          ))}
          {rangePreset === 'custom' && (
            <>
              <input
                type="date"
                className="input"
                style={{ width: 145 }}
                value={customFrom}
                onChange={(e) => setCustomFrom(e.target.value)}
              />
              <input
                type="date"
                className="input"
                style={{ width: 145 }}
                value={customTo}
                onChange={(e) => setCustomTo(e.target.value)}
              />
            </>
          )}
        </div>
      </div>

      {/* User Overview & KPIs */}
      <div className="kpi-grid">
        <div className="glass-card" style={{ padding: 16 }}>
          <div className="metric-label">Account Timeline</div>
          <div style={{ marginTop: 8, fontSize: 13 }}>
            Joined: {overview.registeredAtMs ? new Date(overview.registeredAtMs).toLocaleDateString() : '—'}
          </div>
          <div style={{ fontSize: 13, color: 'var(--text-secondary)' }}>
            Last Sync: {overview.lastSyncAtMs ? new Date(overview.lastSyncAtMs).toLocaleString() : 'Never'}
          </div>
        </div>
        <div className="glass-card" style={{ padding: 16 }}>
          <div className="metric-label">Workout Analytics</div>
          <div className="metric-value" style={{ fontSize: 22 }}>
            {workoutAnalytics.totalCompletedWorkouts} sessions
          </div>
          <div style={{ fontSize: 12, color: 'var(--accent-ember)' }}>
            {workoutAnalytics.totalVolumeKg.toLocaleString()} kg · {workoutAnalytics.totalRepsWorkload} BW reps · {workoutAnalytics.totalTimedDurationSeconds}s
          </div>
        </div>
        <div className="glass-card" style={{ padding: 16 }}>
          <div className="metric-label">Nutrition Analytics</div>
          <div className="metric-value" style={{ fontSize: 22 }}>
            {nutritionAnalytics.avgDailyCalories.toLocaleString()} kcal/day
          </div>
          <div style={{ fontSize: 12, color: 'var(--accent-cyan)' }}>
            {nutritionAnalytics.totalFoodEntries} logged item(s) · {nutritionAnalytics.totalCalories.toLocaleString()} total kcal
          </div>
        </div>
        <div className="glass-card" style={{ padding: 16 }}>
          <div className="metric-label">Consistency</div>
          <div className="metric-value" style={{ fontSize: 22 }}>
            {activityAnalytics.activeDaysCount} active day(s)
          </div>
          <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>
            Target: {overview.nutritionTargets.caloriesKcal ?? 2200} kcal/day
          </div>
        </div>
      </div>

      {/* Charts */}
      <div className="chart-grid">
        <SparkAreaChart
          title="Exercise Volume Progression"
          subtitle="Weighted + effective volume per completed session"
          accentColor="#ff6b35"
          unit=" kg"
          points={workoutAnalytics.volumeTrend.map((v) => ({
            label: v.dateKey.slice(5),
            value: v.volumeKg,
          }))}
        />
        <SparkAreaChart
          title="Daily Calorie Consumption"
          subtitle="Daily energy trend synced from mobile logs"
          accentColor="#38bdf8"
          unit=" kcal"
          points={nutritionAnalytics.dailyTrends.map((n) => ({
            label: n.dateKey.slice(5),
            value: n.totalCaloriesKcal,
          }))}
        />
      </div>

      {/* Exercise Breakdown & Paginated Workouts */}
      <div className="split-grid">
        <div className="glass-card" style={{ padding: 18 }}>
          <div style={{ fontWeight: 700, fontSize: 15, marginBottom: 12 }}>
            Completed Workouts ({workoutAnalytics.pagination.total})
          </div>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Session</th>
                  <th>Date</th>
                  <th>Weighted</th>
                  <th>BW / Timed</th>
                </tr>
              </thead>
              <tbody>
                {workoutAnalytics.workouts.length === 0 ? (
                  <tr>
                    <td colSpan={4} style={{ color: 'var(--text-muted)' }}>
                      No workouts in selected range.
                    </td>
                  </tr>
                ) : (
                  workoutAnalytics.workouts.map((w) => (
                    <tr key={w.id}>
                      <td style={{ fontWeight: 600 }}>{w.name}</td>
                      <td>{new Date(w.startedAtMs).toLocaleDateString()}</td>
                      <td>{w.volumeKg.toLocaleString()} kg</td>
                      <td>
                        {w.repsWorkload} reps · {w.timedSeconds}s
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          {workoutAnalytics.pagination.totalPages > 1 && (
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8, marginTop: 10 }}>
              <button
                className="btn btn-secondary"
                disabled={workoutsPage <= 1}
                onClick={() => setWorkoutsPage((p) => p - 1)}
              >
                Prev
              </button>
              <button
                className="btn btn-secondary"
                disabled={workoutsPage >= workoutAnalytics.pagination.totalPages}
                onClick={() => setWorkoutsPage((p) => p + 1)}
              >
                Next
              </button>
            </div>
          )}
        </div>

        <div className="glass-card" style={{ padding: 18 }}>
          <div style={{ fontWeight: 700, fontSize: 15, marginBottom: 12 }}>
            Exercise Progression Summary
          </div>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Exercise</th>
                  <th>Sets</th>
                  <th>Best / Total</th>
                </tr>
              </thead>
              <tbody>
                {workoutAnalytics.exerciseBreakdown.length === 0 ? (
                  <tr>
                    <td colSpan={3} style={{ color: 'var(--text-muted)' }}>
                      No completed sets yet.
                    </td>
                  </tr>
                ) : (
                  workoutAnalytics.exerciseBreakdown.slice(0, 12).map((ex) => (
                    <tr key={ex.exerciseName}>
                      <td style={{ fontWeight: 600 }}>{ex.exerciseName}</td>
                      <td>{ex.completedSets}</td>
                      <td>
                        {ex.exerciseType === 'duration'
                          ? `${ex.totalTimedSeconds}s total`
                          : `${ex.maxWeightKg}kg max · ${ex.totalReps} reps`}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      </div>

      {/* Food History Table */}
      <div className="glass-card" style={{ padding: 18 }}>
        <div style={{ fontWeight: 700, fontSize: 15, marginBottom: 12 }}>
          Nutrition &amp; Food History ({nutritionAnalytics.pagination.total})
        </div>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Meal</th>
                <th>Food Item</th>
                <th>Portion</th>
                <th>Calories</th>
                <th>Macros (P / C / F)</th>
              </tr>
            </thead>
            <tbody>
              {nutritionAnalytics.entries.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ color: 'var(--text-muted)' }}>
                    No food entries in selected range.
                  </td>
                </tr>
              ) : (
                nutritionAnalytics.entries.map((f) => (
                  <tr key={f.id}>
                    <td>{f.loggedDateKey}</td>
                    <td>{f.mealCategory}</td>
                    <td style={{ fontWeight: 600 }}>{f.foodName}</td>
                    <td>
                      {f.quantity} {f.unit}
                    </td>
                    <td>{Math.round(f.caloriesKcal)} kcal</td>
                    <td>
                      {f.proteinGrams}g / {f.carbsGrams}g / {f.fatGrams}g
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        {nutritionAnalytics.pagination.totalPages > 1 && (
          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8, marginTop: 10 }}>
            <button
              className="btn btn-secondary"
              disabled={nutritionPage <= 1}
              onClick={() => setNutritionPage((p) => p - 1)}
            >
              Prev
            </button>
            <button
              className="btn btn-secondary"
              disabled={nutritionPage >= nutritionAnalytics.pagination.totalPages}
              onClick={() => setNutritionPage((p) => p + 1)}
            >
              Next
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
