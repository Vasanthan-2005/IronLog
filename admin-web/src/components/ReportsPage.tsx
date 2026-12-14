import React, { useMemo, useState } from 'react';
import { Calendar, Dumbbell, Flame, Layers, TrendingUp } from 'lucide-react';
import type { AdminOverviewExtended } from '../api';
import { HoloCard } from './HoloCard';
import { AnimatedMetric, BarComparisonChart, SparkAreaChart } from './TelemetryCharts';

export function ReportsPage({ data }: { data: AdminOverviewExtended }) {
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
    <div style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
      <div className="page-header-row" style={{ marginBottom: 4 }}>
        <div>
          <div className="brand-micro-tag" style={{ marginBottom: 4 }}>
            PERFORMANCE INTELLIGENCE
          </div>
          <h1 className="page-title">Monthly &amp; Yearly Analytics Reports</h1>
          <p className="page-sub">
            Real database workout frequency, training volume, sets/reps &amp; top lift comparisons.
          </p>
        </div>

        <div className="filter-pill-row">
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
        monthlyList.length > 0 &&
        activeMonth && (
          <HoloCard glow>
            <div className="section-header-row">
              <div>
                <h2 className="section-title">Month Focus: {activeMonth.monthKey}</h2>
                <div className="text-xs text-muted">
                  {prevMonth
                    ? `Compared against previous month (${prevMonth.monthKey})`
                    : 'Earliest recorded month in cloud storage'}
                </div>
              </div>
              <select
                className="select"
                style={{ width: 160 }}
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

            <div className="grid-2" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))' }}>
              <div className="kpi-tile">
                <div className="kpi-icon-badge" style={{ background: 'rgba(139,92,246,0.18)', color: '#c4b5fd' }}>
                  <Dumbbell size={17} />
                </div>
                <div className="kpi-value">
                  <AnimatedMetric value={activeMonth.workouts} />
                </div>
                <div className="kpi-label">Workouts Completed</div>
                <span className="kpi-foot-pill">
                  {deltaWorkouts != null
                    ? `${deltaWorkouts >= 0 ? '+' : ''}${deltaWorkouts} vs prev month`
                    : `${activeMonth.activeDays} active days`}
                </span>
              </div>

              <div className="kpi-tile">
                <div className="kpi-icon-badge" style={{ background: 'rgba(56,189,248,0.18)', color: '#38bdf8' }}>
                  <TrendingUp size={17} />
                </div>
                <div className="kpi-value">
                  <AnimatedMetric value={activeMonth.volumeKg} suffix=" kg" />
                </div>
                <div className="kpi-label">Training Volume</div>
                <span className="kpi-foot-pill">
                  {deltaVolume != null
                    ? `${deltaVolume >= 0 ? '+' : ''}${deltaVolume.toLocaleString()} kg vs prev`
                    : `${activeMonth.activeUsers || 1} active athlete(s)`}
                </span>
              </div>

              <div className="kpi-tile">
                <div className="kpi-icon-badge" style={{ background: 'rgba(34,197,94,0.18)', color: '#4ade80' }}>
                  <Layers size={17} />
                </div>
                <div className="kpi-value">
                  <AnimatedMetric value={activeMonth.totalSets} suffix=" sets" />
                </div>
                <div className="kpi-label">Sets &amp; Reps</div>
                <span className="kpi-foot-pill">
                  {activeMonth.totalReps.toLocaleString()} reps
                  {deltaSets != null ? ` (${deltaSets >= 0 ? '+' : ''}${deltaSets})` : ''}
                </span>
              </div>

              <div className="kpi-tile">
                <div className="kpi-icon-badge" style={{ background: 'rgba(245,158,11,0.18)', color: '#fbbf24' }}>
                  <Calendar size={17} />
                </div>
                <div className="kpi-value">
                  <AnimatedMetric value={activeMonth.activeDays} suffix=" d" />
                </div>
                <div className="kpi-label">Consistency Days</div>
                <span className="kpi-foot-pill" style={{ color: '#94a3b8' }}>
                  {Math.round(activeMonth.timedSeconds / 60)} min timed exercises
                </span>
              </div>
            </div>
          </HoloCard>
        )
      ) : (
        yearlyList.length > 0 &&
        activeYear && (
          <HoloCard glow>
            <div className="section-header-row">
              <div>
                <h2 className="section-title">Annual Performance Summary: {activeYear.yearKey}</h2>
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

            <div className="grid-2" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))' }}>
              <div className="kpi-tile">
                <div className="kpi-value"><AnimatedMetric value={activeYear.workouts} /></div>
                <div className="kpi-label">Annual Workouts</div>
                <span className="kpi-foot-pill">Across {activeYear.activeDays} training days</span>
              </div>
              <div className="kpi-tile">
                <div className="kpi-value"><AnimatedMetric value={activeYear.volumeKg} suffix=" kg" /></div>
                <div className="kpi-label">Total Annual Volume</div>
                <span className="kpi-foot-pill">{activeYear.activeUsers || 1} active athlete(s)</span>
              </div>
              <div className="kpi-tile">
                <div className="kpi-value"><AnimatedMetric value={activeYear.totalSets} suffix=" sets" /></div>
                <div className="kpi-label">Annual Sets Completed</div>
                <span className="kpi-foot-pill">{activeYear.totalReps.toLocaleString()} reps logged</span>
              </div>
              <div className="kpi-tile">
                <div className="kpi-value"><AnimatedMetric value={Math.round(activeYear.timedSeconds / 60)} suffix=" min" /></div>
                <div className="kpi-label">Timed Isometric Work</div>
                <span className="kpi-foot-pill" style={{ color: '#94a3b8' }}>Planks &amp; static holds</span>
              </div>
            </div>
          </HoloCard>
        )
      )}

      <div className="grid-2">
        <HoloCard glow>
          <div className="section-header-row">
            <div>
              <h2 className="section-title">
                {tab === 'monthly' ? 'Month-over-Month Progression' : 'Year-over-Year Progression'}
              </h2>
              <div className="text-xs text-muted">Switch metric to compare performance across periods</div>
            </div>
            <div className="filter-pill-row">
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
                  style={{ fontSize: 11, padding: '5px 9px' }}
                  onClick={() => setMetric(k)}
                >
                  {lbl}
                </button>
              ))}
            </div>
          </div>
          <BarComparisonChart
            data={chartSeries}
            color="#8b5cf6"
            secondaryColor="#38bdf8"
            valueSuffix={metricSuffix}
            emptyLabel={`No ${tab} training reports available yet. Sync workouts to view trends.`}
          />
        </HoloCard>

        <HoloCard>
          <div className="section-header-row">
            <div>
              <h2 className="section-title">Muscle Group Volume Distribution</h2>
              <div className="text-xs text-muted">Cumulative kg volume across anatomical muscle groups</div>
            </div>
            <span className="status-badge active">
              <Flame size={12} /> Muscles
            </span>
          </div>
          <BarComparisonChart
            data={(data.muscleGroupVolume || []).slice(0, 8).map((m) => ({
              label: m.muscleSlug.slice(0, 9),
              value: m.volumeKg,
              meta: `${m.muscleSlug}: ${m.volumeKg.toLocaleString()} kg`,
            }))}
            color="#6366f1"
            secondaryColor="#38bdf8"
            valueSuffix=" kg"
            emptyLabel="Complete and sync workouts to populate muscle distribution."
          />
        </HoloCard>
      </div>

      <div className="grid-2">
        <HoloCard>
          <div className="section-header-row">
            <div>
              <h2 className="section-title">Volume Curve Across Periods</h2>
              <div className="text-xs text-muted">Smoothed progression line from real synced sessions</div>
            </div>
          </div>
          <SparkAreaChart
            data={chartSeries}
            color="#38bdf8"
            secondaryColor="#8b5cf6"
            valueSuffix={metricSuffix}
            emptyLabel="No progression points recorded yet."
          />
        </HoloCard>

        <HoloCard>
          <div className="section-header-row">
            <div>
              <h2 className="section-title">Top Performing Exercises</h2>
              <div className="text-xs text-muted">Highest total tonnage &amp; max loads lifted across athletes</div>
            </div>
            <span className="status-badge active">{(data.topExercises || []).length} lifts</span>
          </div>
          {!data.topExercises || data.topExercises.length === 0 ? (
            <div className="chart-empty-box" style={{ height: 120 }}>
              No exercise telemetry recorded yet.
            </div>
          ) : (
            <div className="table-scroll">
              <table className="data-table">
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
                      <td style={{ textTransform: 'capitalize' }} className="text-muted">
                        {ex.primaryMuscleSlug}
                      </td>
                      <td>{ex.completedSets}</td>
                      <td>{ex.maxWeightKg > 0 ? `${ex.maxWeightKg} kg` : '—'}</td>
                      <td style={{ fontWeight: 700, color: '#c4b5fd' }}>
                        {ex.totalVolumeKg.toLocaleString()} kg
                      </td>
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
