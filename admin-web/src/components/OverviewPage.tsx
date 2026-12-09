import { useEffect, useState } from 'react';
import { AdminOverviewResponse, fetchAdminOverview } from '../api';
import { AnimatedMetric, SparkAreaChart } from './TelemetryCharts';

function formatTimeAgo(ms: number | null): string {
  if (!ms) return 'Never';
  const diffSec = Math.max(0, Math.floor((Date.now() - ms) / 1000));
  if (diffSec < 60) return `${diffSec}s ago`;
  if (diffSec < 3600) return `${Math.floor(diffSec / 60)}m ago`;
  if (diffSec < 86400) return `${Math.floor(diffSec / 3600)}h ago`;
  return new Date(ms).toLocaleDateString();
}

export function OverviewPage({
  apiBase,
  token,
  onSelectUser,
  onNavigateUsers,
}: {
  apiBase: string;
  token: string;
  onSelectUser: (userId: string) => void;
  onNavigateUsers: () => void;
}) {
  const [data, setData] = useState<AdminOverviewResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  async function load() {
    setLoading(true);
    setError('');
    try {
      const res = await fetchAdminOverview(apiBase, token);
      setData(res);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load telemetry.');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
  }, [apiBase, token]);

  if (loading && !data) {
    return (
      <div className="glass-card" style={{ padding: 36, textAlign: 'center' }}>
        Synchronizing MongoDB platform telemetry...
      </div>
    );
  }

  if (error) {
    return (
      <div className="glass-card" style={{ padding: 28 }}>
        <div style={{ color: '#fca5a5', marginBottom: 12 }}>{error}</div>
        <button className="btn btn-secondary" onClick={load}>
          Retry Connection
        </button>
      </div>
    );
  }

  if (!data) return null;
  const { kpis, syncStatus, userGrowth, dailyActivityStats, recentActivity } = data;

  return (
    <div>
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          gap: 12,
          flexWrap: 'wrap',
          marginBottom: 18,
        }}
      >
        <div>
          <h1 style={{ margin: 0, fontSize: 24, fontWeight: 800 }}>
            Platform Overview
          </h1>
          <div style={{ color: 'var(--text-secondary)', fontSize: 13 }}>
            Real-time metrics aggregated directly from synchronized user records
          </div>
        </div>
        <div style={{ display: 'flex', gap: 10 }}>
          <button className="btn btn-secondary" onClick={load}>
            Refresh Telemetry
          </button>
          <button className="btn btn-primary" onClick={onNavigateUsers}>
            Manage Users →
          </button>
        </div>
      </div>

      <div className="kpi-grid">
        <div className="glass-card glass-card-interactive" style={{ padding: 18 }}>
          <div className="metric-label">Total Registered Users</div>
          <div className="metric-value">
            <AnimatedMetric value={kpis.totalUsers} />
          </div>
          <div style={{ fontSize: 12, color: 'var(--accent-cyan)', marginTop: 4 }}>
            {kpis.activeUsers7d} active in last 7 days
          </div>
        </div>

        <div className="glass-card glass-card-interactive" style={{ padding: 18 }}>
          <div className="metric-label">Completed Workouts</div>
          <div className="metric-value">
            <AnimatedMetric value={kpis.totalWorkouts} />
          </div>
          <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 4 }}>
            {kpis.totalRepsWorkload.toLocaleString()} BW reps logged
          </div>
        </div>

        <div className="glass-card glass-card-interactive" style={{ padding: 18 }}>
          <div className="metric-label">Food Entries</div>
          <div className="metric-value">
            <AnimatedMetric value={kpis.totalFoodEntries} />
          </div>
          <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 4 }}>
            Macros synced offline-first
          </div>
        </div>

        <div className="glass-card glass-card-interactive" style={{ padding: 18 }}>
          <div className="metric-label">Total Exercise Volume</div>
          <div className="metric-value" style={{ color: 'var(--accent-ember)' }}>
            <AnimatedMetric value={kpis.totalVolumeKg} suffix=" kg" />
          </div>
          <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 4 }}>
            + {kpis.totalTimedDurationSeconds.toLocaleString()}s timed workload
          </div>
        </div>
      </div>

      <div className="chart-grid">
        <SparkAreaChart
          title="User Growth (14d)"
          subtitle="Cumulative registered athlete accounts"
          accentColor="#38bdf8"
          points={userGrowth.map((g) => ({
            label: g.dateKey.slice(5),
            value: g.cumulativeUsers,
          }))}
        />
        <SparkAreaChart
          title="Daily Synchronized Volume"
          subtitle="Aggregated training volume (kg) over the past 14 days"
          accentColor="#ff6b35"
          unit=" kg"
          points={dailyActivityStats.map((d) => ({
            label: d.dateKey.slice(5),
            value: d.volumeKg,
          }))}
        />
      </div>

      <div className="split-grid">
        <div className="glass-card" style={{ padding: 20 }}>
          <div style={{ fontWeight: 700, fontSize: 15, marginBottom: 14 }}>
            Recent User Activity
          </div>
          {recentActivity.length === 0 ? (
            <div style={{ color: 'var(--text-muted)', fontSize: 13 }}>
              No cloud activity recorded yet. Sync an athlete account to see live events.
            </div>
          ) : (
            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>Athlete</th>
                    <th>Activity</th>
                    <th>Detail</th>
                    <th>When</th>
                  </tr>
                </thead>
                <tbody>
                  {recentActivity.map((act, idx) => (
                    <tr
                      key={`${act.userId}-${act.timestampMs}-${idx}`}
                      className="clickable-row"
                      onClick={() => onSelectUser(act.userId)}
                    >
                      <td style={{ fontWeight: 600 }}>{act.userName}</td>
                      <td>
                        <span
                          className={`badge ${
                            act.type === 'workout'
                              ? 'badge-active'
                              : act.type === 'food'
                                ? 'badge-warn'
                                : 'badge-cyan'
                          }`}
                        >
                          {act.type}
                        </span>{' '}
                        {act.title}
                      </td>
                      <td style={{ color: 'var(--text-secondary)' }}>{act.meta}</td>
                      <td style={{ color: 'var(--text-secondary)' }}>
                        {formatTimeAgo(act.timestampMs)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        <div className="glass-card" style={{ padding: 20 }}>
          <div style={{ fontWeight: 700, fontSize: 15, marginBottom: 14 }}>
            Synchronization Status
          </div>
          <div style={{ display: 'grid', gap: 12 }}>
            <div
              style={{
                padding: 14,
                borderRadius: 12,
                background: 'rgba(255,255,255,0.03)',
                border: '1px solid var(--border-glass)',
              }}
            >
              <div className="metric-label">Total Sync Batches</div>
              <div style={{ fontSize: 22, fontWeight: 800, marginTop: 4 }}>
                {syncStatus.totalSyncBatches.toLocaleString()}
              </div>
            </div>
            <div
              style={{
                padding: 14,
                borderRadius: 12,
                background: 'rgba(255,255,255,0.03)',
                border: '1px solid var(--border-glass)',
              }}
            >
              <div className="metric-label">Synced Last 24h</div>
              <div style={{ fontSize: 22, fontWeight: 800, marginTop: 4, color: '#4ade80' }}>
                {syncStatus.usersSynced24h} / {kpis.totalUsers} users
              </div>
            </div>
            <div
              style={{
                padding: 14,
                borderRadius: 12,
                background: 'rgba(255,255,255,0.03)',
                border: '1px solid var(--border-glass)',
              }}
            >
              <div className="metric-label">Last Global Sync</div>
              <div style={{ fontSize: 14, fontWeight: 700, marginTop: 4 }}>
                {syncStatus.lastGlobalSyncAtMs
                  ? new Date(syncStatus.lastGlobalSyncAtMs).toLocaleString()
                  : 'No batches yet'}
              </div>
              <div style={{ fontSize: 12, color: 'var(--text-secondary)', marginTop: 2 }}>
                {syncStatus.usersNeverSynced} user(s) awaiting initial sync
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
