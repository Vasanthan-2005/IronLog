import { AdminOverviewResponse } from '../api';
import { HoloCard } from './HoloCard';
import { AnimatedMetric, BarComparisonChart, SparkAreaChart } from './TelemetryCharts';

function formatRelative(ms: number | null) {
  if (!ms) return 'Never';
  const diffMin = Math.round((Date.now() - ms) / 60000);
  if (diffMin < 1) return 'Just now';
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.round(diffMin / 60);
  if (diffHr < 48) return `${diffHr}h ago`;
  return new Date(ms).toLocaleDateString();
}

export function OverviewPage({
  data,
  onSelectUser,
  onRefresh,
  onNavigateUsers,
  onNavigateReports,
}: {
  data: AdminOverviewResponse;
  onSelectUser: (userId: string) => void;
  onRefresh: () => void;
  onNavigateUsers: () => void;
  onNavigateReports?: () => void;
}) {
  const volumeChart = data.dailyActivityStats.map((d) => ({
    label: d.dateKey.slice(5),
    value: d.volumeKg,
    meta: `${d.workouts} session(s) · ${Math.round(d.timedSeconds / 60)}m hold`,
  }));

  const calorieChart = data.dailyActivityStats.map((d) => ({
    label: d.dateKey.slice(5),
    value: d.caloriesConsumed,
    meta: `${d.foodEntries} meals`,
  }));

  const growthChart = data.userGrowth.map((g) => ({
    label: g.dateKey.slice(5),
    value: g.cumulativeUsers,
    meta: `+${g.newUsers} joined`,
  }));

  return (
    <div className="stack-gap-lg">
      <div className="page-header-row">
        <div>
          <div className="eyebrow">ATHLETIC TELEMETRY OVERVIEW</div>
          <h2 className="page-title">Gym Floor &amp; Cloud Performance</h2>
          <p className="text-muted text-sm" style={{ margin: '4px 0 0' }}>
            Live training tonnage, isometric workload, nutrition intake &amp; MongoDB sync health.
          </p>
        </div>
        <div className="row-wrap">
          {onNavigateReports && (
            <button type="button" className="btn btn-secondary" onClick={onNavigateReports}>
              Monthly &amp; Yearly Reports →
            </button>
          )}
          <button type="button" className="btn btn-secondary" onClick={onNavigateUsers}>
            Athlete Roster →
          </button>
          <button type="button" className="btn btn-primary" onClick={onRefresh}>
            Refresh Telemetry
          </button>
        </div>
      </div>

      <div className="kpi-grid">
        <HoloCard corners>
          <div className="metric-label">Registered Athletes</div>
          <div className="metric-value">
            <AnimatedMetric value={data.kpis.totalUsers} />
          </div>
          <div className="text-xs text-muted" style={{ marginTop: 6 }}>
            <span className="badge badge-active">{data.kpis.activeUsers7d} active 7d</span>
          </div>
        </HoloCard>

        <HoloCard corners>
          <div className="metric-label">Completed Workouts</div>
          <div className="metric-value" style={{ color: 'var(--accent-ember)' }}>
            <AnimatedMetric value={data.kpis.totalWorkouts} />
          </div>
          <div className="text-xs text-muted" style={{ marginTop: 6 }}>
            Verified completed gym &amp; bodyweight sessions
          </div>
        </HoloCard>

        <HoloCard corners>
          <div className="metric-label">Total Lifted Tonnage</div>
          <div className="metric-value" style={{ color: 'var(--accent-cyan)' }}>
            <AnimatedMetric value={data.kpis.totalVolumeKg} suffix="kg" />
          </div>
          <div className="text-xs text-muted" style={{ marginTop: 6 }}>
            {data.kpis.totalRepsWorkload.toLocaleString()} BW reps ·{' '}
            {Math.round(data.kpis.totalTimedDurationSeconds / 60)}m timed holds
          </div>
        </HoloCard>

        <HoloCard corners>
          <div className="metric-label">Food &amp; Macro Entries</div>
          <div className="metric-value">
            <AnimatedMetric value={data.kpis.totalFoodEntries} />
          </div>
          <div className="text-xs text-muted" style={{ marginTop: 6 }}>
            {data.syncStatus.totalSyncBatches.toLocaleString()} idempotent sync batches
          </div>
        </HoloCard>
      </div>

      <div className="chart-grid">
        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Daily Training Tonnage (14 Days)</div>
              <div className="text-xs text-muted">Weighted &amp; bodyweight kg volume across athletes</div>
            </div>
            <span className="badge badge-cyan">Workload</span>
          </div>
          <BarComparisonChart
            data={volumeChart}
            color="#ff6b35"
            secondaryColor="#f59e0b"
            valueSuffix=" kg"
            emptyLabel="No workout volume synced in the last 14 days."
          />
        </HoloCard>

        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Athlete Roster Growth</div>
              <div className="text-xs text-muted">Cumulative athletes registered in cloud vault</div>
            </div>
            <span className="badge badge-active">Growth</span>
          </div>
          <SparkAreaChart
            data={growthChart}
            color="#38bdf8"
            emptyLabel="No athlete accounts registered yet."
          />
        </HoloCard>
      </div>

      <div className="chart-grid">
        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Platform Calorie Logging (14 Days)</div>
              <div className="text-xs text-muted">Aggregated athlete nutrition telemetry</div>
            </div>
            <span className="badge badge-warn">Nutrition</span>
          </div>
          <SparkAreaChart
            data={calorieChart}
            color="#22c55e"
            valueSuffix=" kcal"
            emptyLabel="No food entries synced in the last 14 days."
          />
        </HoloCard>

        <HoloCard>
          <div className="section-head">
            <div>
              <div className="card-title">Cloud Sync Infrastructure</div>
              <div className="text-xs text-muted">Offline SQLite queue → MongoDB Atlas health</div>
            </div>
            <span className="badge badge-active">Healthy</span>
          </div>
          <div className="stack-gap" style={{ marginTop: 8 }}>
            <div className="kv-row">
              <span className="text-muted">Athletes synced (24h)</span>
              <strong>{data.syncStatus.usersSynced24h}</strong>
            </div>
            <div className="kv-row">
              <span className="text-muted">Never synced yet</span>
              <strong>{data.syncStatus.usersNeverSynced}</strong>
            </div>
            <div className="kv-row">
              <span className="text-muted">Last global sync</span>
              <strong>{formatRelative(data.syncStatus.lastGlobalSyncAtMs)}</strong>
            </div>
            <div className="kv-row">
              <span className="text-muted">Idempotent sync batches</span>
              <strong>{data.syncStatus.totalSyncBatches}</strong>
            </div>
          </div>
        </HoloCard>
      </div>

      <HoloCard>
        <div className="section-head">
          <div>
            <div className="card-title">Live Athlete Training &amp; Nutrition Stream</div>
            <div className="text-xs text-muted">
              Click any athlete row to launch their 3D anatomy &amp; progression dashboard
            </div>
          </div>
          <span className="badge badge-cyan">{data.recentActivity.length} events</span>
        </div>

        {data.recentActivity.length === 0 ? (
          <div className="chart-empty-box" style={{ height: 110 }}>
            No synchronized athlete events yet. Complete a workout or food entry in mobile app and sync.
          </div>
        ) : (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Event</th>
                  <th>Athlete</th>
                  <th>Session / Food</th>
                  <th>Detail</th>
                  <th>Time</th>
                </tr>
              </thead>
              <tbody>
                {data.recentActivity.map((act, idx) => (
                  <tr
                    key={`${act.userId}-${act.timestampMs}-${idx}`}
                    className="clickable-row"
                    onClick={() => onSelectUser(act.userId)}
                  >
                    <td>
                      <span
                        className={`badge ${
                          act.type === 'workout'
                            ? 'badge-active'
                            : act.type === 'sync'
                            ? 'badge-cyan'
                            : 'badge-warn'
                        }`}
                      >
                        {act.type}
                      </span>
                    </td>
                    <td style={{ fontWeight: 700 }}>{act.userName}</td>
                    <td>{act.title}</td>
                    <td className="text-muted">{act.meta}</td>
                    <td className="text-muted">{formatRelative(act.timestampMs)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </HoloCard>
    </div>
  );
}
