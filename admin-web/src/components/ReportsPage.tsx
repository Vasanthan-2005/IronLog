import { useMemo, useState } from 'react';
import { AdminOverviewResponse } from '../api';
import { HoloCard } from './HoloCard';
import { AnimatedMetric, BarComparisonChart, SparkAreaChart } from './TelemetryCharts';

export function ReportsPage({ data }: { data: AdminOverviewResponse }) {
  const [tab, setTab] = useState<'monthly' | 'yearly'>('monthly');
  const [metric, setMetric] = useState<'volumeKg' | 'workouts' | 'totalSets' | 'totalReps'>('volumeKg');

  const monthlyList = useMemo(
    () => [...(data.monthlyReports || [])].sort((a, b) => a.monthKey.localeCompare(b.monthKey)),
    [data.monthlyReports],
  );
  const yearlyList = useMemo(
    () => [...(data.yearlyReports || [])].sort((a, b) => a.yearKey.localeCompare(b.yearKey)),
    [data.yearlyReports],
  );

  const [selectedMonthKey, setSelectedMonthKey] = useState<string>(
    () => monthlyList[monthlyList.length - 1]?.monthKey || '',
  );
  const [selectedYearKey, setSelectedYearKey] = useState<string>(
    () => yearlyList[yearlyList.length - 1]?.yearKey || '',
  );

  const activeMonth = useMemo(() => {
    if (monthlyList.length === 0) return null;
    return monthlyList.find((m) => m.monthKey === selectedMonthKey) || monthlyList[monthlyList.length - 1];
  }, [monthlyList, selectedMonthKey]);

  const prevMonth = useMemo(() => {
    if (!activeMonth) return null;
    const idx = monthlyList.findIndex((m) => m.monthKey === activeMonth.monthKey);
    return idx > 0 ? monthlyList[idx - 1] : null;
  }, [monthlyList, activeMonth]);

  const activeYear = useMemo(() => {
    if (yearlyList.length === 0) return null;
    return yearlyList.find((y) => y.yearKey === selectedYearKey) || yearlyList[yearlyList.length - 1];
  }, [yearlyList, selectedYearKey]);

  const metricSuffix =
    metric === 'volumeKg' ? ' kg' : metric === 'workouts' ? ' sessions' : metric === 'totalSets' ? ' sets' : ' reps';

  const chartSeries = (tab === 'monthly' ? monthlyList : yearlyList).map((b) => ({
    label: b.label,
    value: Number(b[metric]) || 0,
    meta: `${b.workouts} workouts · ${b.volumeKg.toLocaleString()} kg · ${b.activeDays} active days`,
  }));

  const deltaWorkouts = activeMonth && prevMonth ? activeMonth.workouts - prevMonth.workouts : null;
  const deltaVolume = activeMonth && prevMonth ? activeMonth.volumeKg - prevMonth.volumeKg : null;
  const deltaSets = activeMonth && prevMonth ? activeMonth.totalSets - prevMonth.totalSets : null;

  return (
    <div className="stack-gap-lg">
      <div className="page-header-row">
        <div>
          <div className="eyebrow">PERFORMANCE INTELLIGENCE</div>
          <h2 className="page-title">Monthly &amp; Yearly Analytics Reports</h2>
          <p className="text-muted text-sm" style={{ margin: '4px 0 0' }}>
            Data-driven workout frequency, training volume, sets/reps, muscle distribution &amp; progression.
          </p>
        </div>

        <div className="row-wrap">
          <button
            type="button"
            className={`nav-pill ${tab === 'monthly' ? 'active' : ''}`}
            onClick={() => setTab('monthly')}
          >
            Monthly Reports
          </button>
          <button
            type="button"
            className={`nav-pill ${tab === 'yearly' ? 'active' : ''}`}
            onClick={() => setTab('yearly')}
          >
            Yearly Reports
          </button>
        </div>
      </div>

      {tab === 'monthly' ? (
        <>
          {monthlyList.length > 0 && activeMonth && (
            <HoloCard>
              <div className="section-head" style={{ marginBottom: 14 }}>
                <div>
                  <div className="card-title">Month Focus: {activeMonth.monthKey}</div>
                  <div className="text-xs text-muted">
                    {prevMonth
                      ? `Compared against previous month (${prevMonth.monthKey})`
                      : 'Earliest recorded month in cloud storage'}
                  </div>
                </div>
                <select
                  className="select"
                  style={{ width: 170 }}
                  value={activeMonth.monthKey}
                  onChange={(e) => setSelectedMonthKey(e.target.value)}
                >
                  {[...monthlyList].reverse().map((m) => (
                    <option key={m.monthKey} value={m.monthKey}>
                      {m.monthKey}
                    </option>
                  ))}
                </select>
              </div>

              <div className="kpi-grid">
                <HoloCard>
                  <div className="metric-label">Workouts Completed</div>
                  <div className="metric-value">
                    <AnimatedMetric value={activeMonth.workouts} />
                  </div>
                  <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                    {deltaWorkouts != null
                      ? `${deltaWorkouts >= 0 ? '+' : ''}${deltaWorkouts} vs prev month`
                      : `${activeMonth.activeDays} active days`}
                  </div>
                </HoloCard>
                <HoloCard>
                  <div className="metric-label">Training Volume</div>
                  <div className="metric-value" style={{ color: 'var(--accent-ember)' }}>
                    <AnimatedMetric value={activeMonth.volumeKg} suffix="kg" />
                  </div>
                  <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                    {deltaVolume != null
                      ? `${deltaVolume >= 0 ? '+' : ''}${deltaVolume.toLocaleString()} kg vs prev`
                      : `${activeMonth.activeUsers || 1} active athlete(s)`}
                  </div>
                </HoloCard>
                <HoloCard>
                  <div className="metric-label">Sets &amp; Reps</div>
                  <div className="metric-value" style={{ color: 'var(--accent-cyan)' }}>
                    <AnimatedMetric value={activeMonth.totalSets} suffix="sets" />
                  </div>
                  <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                    {activeMonth.totalReps.toLocaleString()} reps
                    {deltaSets != null ? ` (${deltaSets >= 0 ? '+' : ''}${deltaSets} sets)` : ''}
                  </div>
                </HoloCard>
                <HoloCard>
                  <div className="metric-label">Consistency Days</div>
                  <div className="metric-value">
                    <AnimatedMetric value={activeMonth.activeDays} suffix="days" />
                  </div>
                  <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                    {Math.round(activeMonth.timedSeconds / 60)} min timed exercises
                  </div>
                </HoloCard>
              </div>
            </HoloCard>
          )}
        </>
      ) : (
        yearlyList.length > 0 &&
        activeYear && (
          <HoloCard>
            <div className="section-head" style={{ marginBottom: 14 }}>
              <div>
                <div className="card-title">Annual Performance Summary: {activeYear.yearKey}</div>
                <div className="text-xs text-muted">Full-year cumulative cloud volume, sessions &amp; consistency</div>
              </div>
              <select
                className="select"
                style={{ width: 150 }}
                value={activeYear.yearKey}
                onChange={(e) => setSelectedYearKey(e.target.value)}
              >
                {[...yearlyList].reverse().map((y) => (
                  <option key={y.yearKey} value={y.yearKey}>
                    {y.yearKey}
                  </option>
                ))}
              </select>
            </div>
            <div className="kpi-grid">
              <HoloCard>
                <div className="metric-label">Annual Workouts</div>
                <div className="metric-value">
                  <AnimatedMetric value={activeYear.workouts} />
                </div>
                <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                  Across {activeYear.activeDays} training days
                </div>
              </HoloCard>
              <HoloCard>
                <div className="metric-label">Total Annual Volume</div>
                <div className="metric-value" style={{ color: 'var(--accent-ember)' }}>
                  <AnimatedMetric value={activeYear.volumeKg} suffix="kg" />
                </div>
                <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                  {activeYear.activeUsers || 1} active athlete(s)
                </div>
              </HoloCard>
              <HoloCard>
                <div className="metric-label">Annual Sets Completed</div>
                <div className="metric-value" style={{ color: 'var(--accent-cyan)' }}>
                  <AnimatedMetric value={activeYear.totalSets} suffix="sets" />
                </div>
                <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                  {activeYear.totalReps.toLocaleString()} total reps logged
                </div>
              </HoloCard>
              <HoloCard>
                <div className="metric-label">Timed Isometric Work</div>
                <div className="metric-value">
                  <AnimatedMetric value={Math.round(activeYear.timedSeconds / 60)} suffix="min" />
                </div>
                <div className="text-xs text-muted" style={{ marginTop: 4 }}>
                  Plank, holds &amp; timed exercises
                </div>
              </HoloCard>
            </div>
          </HoloCard>
        )
      )}

      <div className="chart-grid">
        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">
                {tab === 'monthly' ? 'Month-over-Month Progression' : 'Year-over-Year Progression'}
              </div>
              <div className="text-xs text-muted">Switch metric to compare performance across periods</div>
            </div>
            <div className="segment-group">
              {(
                [
                  ['volumeKg', 'Volume'],
                  ['workouts', 'Workouts'],
                  ['totalSets', 'Sets'],
                  ['totalReps', 'Reps'],
                ] as const
              ).map(([k, lbl]) => (
                <button
                  key={k}
                  type="button"
                  className={`nav-pill ${metric === k ? 'active' : ''}`}
                  style={{ fontSize: 11, padding: '4px 9px' }}
                  onClick={() => setMetric(k)}
                >
                  {lbl}
                </button>
              ))}
            </div>
          </div>
          <BarComparisonChart
            data={chartSeries}
            color="#ff6b35"
            secondaryColor="#38bdf8"
            valueSuffix={metricSuffix}
            emptyLabel={`No ${tab} training reports available yet. Sync workouts to view trends.`}
          />
        </HoloCard>

        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Muscle Group Volume Distribution</div>
              <div className="text-xs text-muted">Cumulative kg volume across anatomical muscle groups</div>
            </div>
            <span className="badge badge-cyan">Muscles</span>
          </div>
          <BarComparisonChart
            data={(data.muscleGroupVolume || []).slice(0, 8).map((m) => ({
              label: m.muscleSlug.slice(0, 9),
              value: m.volumeKg,
              meta: `${m.muscleSlug}: ${m.volumeKg.toLocaleString()} kg`,
            }))}
            color="#ef4444"
            secondaryColor="#fb923c"
            valueSuffix=" kg"
            emptyLabel="Complete and sync workouts to populate muscle distribution."
          />
        </HoloCard>
      </div>

      <div className="chart-grid">
        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Volume Curve Across Periods</div>
              <div className="text-xs text-muted">Smoothed progression line from real synced sessions</div>
            </div>
          </div>
          <SparkAreaChart
            data={chartSeries}
            color="#38bdf8"
            valueSuffix={metricSuffix}
            emptyLabel="No progression points recorded yet."
          />
        </HoloCard>

        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Top Performing Exercises</div>
              <div className="text-xs text-muted">Highest total tonnage &amp; max loads lifted across athletes</div>
            </div>
            <span className="badge badge-active">{(data.topExercises || []).length} lifts</span>
          </div>
          {!data.topExercises || data.topExercises.length === 0 ? (
            <div className="chart-empty-box" style={{ height: 120 }}>
              No exercise telemetry recorded yet.
            </div>
          ) : (
            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>Exercise</th>
                    <th>Muscle</th>
                    <th>Sets</th>
                    <th>Max Load</th>
                    <th>Total Vol</th>
                  </tr>
                </thead>
                <tbody>
                  {data.topExercises.slice(0, 10).map((ex) => (
                    <tr key={ex.exerciseName}>
                      <td style={{ fontWeight: 700 }}>{ex.exerciseName}</td>
                      <td style={{ textTransform: 'capitalize' }}>{ex.primaryMuscleSlug}</td>
                      <td>{ex.completedSets}</td>
                      <td>{ex.maxWeightKg > 0 ? `${ex.maxWeightKg} kg` : '—'}</td>
                      <td style={{ fontWeight: 700 }}>{ex.totalVolumeKg.toLocaleString()} kg</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </HoloCard>
      </div>
    </div>
  );
}
