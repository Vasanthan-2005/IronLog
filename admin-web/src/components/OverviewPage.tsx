import React, { useMemo, useState } from 'react';
import type { AdminOverviewExtended, AdminUserSummaryExtended } from '../api';
import { AnimatedMetric, BarComparisonChart, SparkAreaChart } from './TelemetryCharts';

function formatRelativeAgo(ms?: number | null): string {
  if (!ms) return '—';
  const diffMin = Math.max(0, Math.floor((Date.now() - ms) / 60000));
  if (diffMin < 1) return 'Just now';
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDays = Math.floor(diffHr / 24);
  if (diffDays < 30) return `${diffDays}d ago`;
  return new Date(ms).toLocaleDateString();
}

export type OverviewRangePreset = '7d' | '30d' | '90d' | 'all';

export function OverviewPage({
  adminName,
  overview,
  recentUsers = [],
  rangePreset,
  onChangeRangePreset,
  onSelectUser,
  onViewAllUsers,
  sectionMode = 'dashboard',
}: {
  adminName: string;
  overview: AdminOverviewExtended;
  recentUsers?: AdminUserSummaryExtended[];
  rangePreset: OverviewRangePreset;
  onChangeRangePreset: (preset: OverviewRangePreset) => void;
  onSelectUser: (userId: string) => void;
  onViewAllUsers: () => void;
  sectionMode?: 'dashboard' | 'analytics' | 'achievements';
}) {
  const [activityChartMetric, setActivityChartMetric] = useState<'workouts' | 'volume'>('workouts');

  const kpis = overview.kpis;
  const inactiveCount =
    kpis.inactiveUsers !== undefined
      ? kpis.inactiveUsers
      : Math.max(0, (kpis.totalUsers || 0) - (kpis.activeUsers7d || 0));
  const totalPrs = kpis.totalPrs ?? 0;

  const activitySeries = useMemo(() => {
    return (overview.dailyActivityStats || []).map((d) => ({
      label: d.dateKey.slice(5),
      value: activityChartMetric === 'workouts' ? d.workouts : d.volumeKg,
      meta:
        activityChartMetric === 'workouts'
          ? `${d.volumeKg.toLocaleString()} kg · ${d.foodEntries} meals`
          : `${d.workouts} workouts · ${Math.round(d.caloriesConsumed).toLocaleString()} kcal`,
    }));
  }, [overview.dailyActivityStats, activityChartMetric]);

  const userPhotoById = useMemo(() => {
    const m = new Map<string, string | null>();
    for (const u of recentUsers) {
      m.set(u.userId, u.photoUrl ?? null);
    }
    return m;
  }, [recentUsers]);

  const recentAchievements = overview.recentAchievements || [];

  if (sectionMode === 'achievements') {
    return (
      <div>
        <div className="page-header-row">
          <div>
            <h1 className="page-title">Platform Achievements & PRs</h1>
            <p className="page-sub">
              Real-time chronological personal records & training milestones computed from synchronized user workouts.
            </p>
          </div>
          <select
            className="select"
            value={rangePreset}
            onChange={(e) => onChangeRangePreset(e.target.value as OverviewRangePreset)}
          >
            <option value="7d">Last 7 Days</option>
            <option value="30d">Last 30 Days</option>
            <option value="90d">Last 90 Days</option>
            <option value="all">All Time</option>
          </select>
        </div>

        <div className="kpi-grid-5">
          <div className="kpi-tile">
            <div className="kpi-icon-badge" style={{ background: 'rgba(139,92,246,0.18)', color: '#c4b5fd' }}>PR</div>
            <div className="kpi-value"><AnimatedMetric value={totalPrs} /></div>
            <div className="kpi-label">Total Personal Records</div>
          </div>
          <div className="kpi-tile">
            <div className="kpi-icon-badge" style={{ background: 'rgba(245,158,11,0.18)', color: '#fbbf24' }}>MS</div>
            <div className="kpi-value"><AnimatedMetric value={recentAchievements.length} /></div>
            <div className="kpi-label">Recent Milestones Shown</div>
          </div>
          <div className="kpi-tile">
            <div className="kpi-icon-badge" style={{ background: 'rgba(59,130,246,0.18)', color: '#93c5fd' }}>WK</div>
            <div className="kpi-value"><AnimatedMetric value={kpis.totalWorkouts} /></div>
            <div className="kpi-label">Completed Workouts</div>
          </div>
          <div className="kpi-tile">
            <div className="kpi-icon-badge" style={{ background: 'rgba(34,197,94,0.18)', color: '#86efac' }}>KG</div>
            <div className="kpi-value"><AnimatedMetric value={kpis.totalVolumeKg} /></div>
            <div className="kpi-label">Total Volume (kg)</div>
          </div>
          <div className="kpi-tile">
            <div className="kpi-icon-badge" style={{ background: 'rgba(56,189,248,0.18)', color: '#7dd3fc' }}>TM</div>
            <div className="kpi-value"><AnimatedMetric value={Math.round(kpis.totalTimedDurationSeconds / 60)} suffix="m" /></div>
            <div className="kpi-label">Timed Workload</div>
          </div>
        </div>

        <div className="glass-card glass-card-glow">
          <div className="section-header-row">
            <h2 className="section-title">Verified PR Breakthroughs & Milestone Feed</h2>
            <span className="text-xs text-muted">{recentAchievements.length} entry(s)</span>
          </div>
          {recentAchievements.length === 0 ? (
            <div className="chart-empty-box" style={{ height: 140 }}>
              No personal records or milestones recorded in the selected date window yet.
            </div>
          ) : (
            <div className="grid-2">
              {recentAchievements.map((ach) => (
                <button
                  key={ach.id}
                  type="button"
                  className="activity-item"
                  onClick={() => onSelectUser(ach.userId)}
                >
                  <div className="trophy-pill">{ach.type === 'pr' ? 'PR' : 'MS'}</div>
                  <div style={{ flex: 1 }}>
                    <div style={{ fontWeight: 700, fontSize: 13 }}>{ach.title}</div>
                    <div className="text-xs text-muted">
                      {ach.subtitle || ach.userName} · {formatRelativeAgo(ach.timestampMs)}
                    </div>
                  </div>
                  <span className="text-xs" style={{ color: '#c4b5fd', fontWeight: 700 }}>
                    View Athlete -&gt;
                  </span>
                </button>
              ))}
            </div>
          )}
        </div>
      </div>
    );
  }

  if (sectionMode === 'analytics') {
    return (
      <div>
        <div className="page-header-row">
          <div>
            <h1 className="page-title">Platform Analytics & Telemetry</h1>
            <p className="page-sub">
              Real community training load, muscle distribution, user growth, and top exercises from MongoDB records.
            </p>
          </div>
          <select
            className="select"
            value={rangePreset}
            onChange={(e) => onChangeRangePreset(e.target.value as OverviewRangePreset)}
          >
            <option value="7d">Last 7 Days</option>
            <option value="30d">Last 30 Days</option>
            <option value="90d">Last 90 Days</option>
            <option value="all">All Time</option>
          </select>
        </div>

        <div className="grid-2" style={{ marginBottom: 16 }}>
          <div className="glass-card glass-card-glow">
            <div className="section-header-row">
              <h2 className="section-title">Daily Workout Activity</h2>
              <div className="filter-pill-row">
                <button
                  type="button"
                  className={`nav-pill ${activityChartMetric === 'workouts' ? 'active' : ''}`}
                  onClick={() => setActivityChartMetric('workouts')}
                >
                  Workouts
                </button>
                <button
                  type="button"
                  className={`nav-pill ${activityChartMetric === 'volume' ? 'active' : ''}`}
                  onClick={() => setActivityChartMetric('volume')}
                >
                  Volume (kg)
                </button>
              </div>
            </div>
            <SparkAreaChart
              data={activitySeries}
              color="#8b5cf6"
              secondaryColor="#38bdf8"
              valueSuffix={activityChartMetric === 'workouts' ? '' : ' kg'}
            />
          </div>

          <div className="glass-card">
            <div className="section-header-row">
              <h2 className="section-title">Cumulative User Growth</h2>
              <span className="text-xs text-muted">{kpis.totalUsers} registered</span>
            </div>
            <SparkAreaChart
              data={(overview.userGrowth || []).map((g) => ({
                label: g.dateKey.slice(5),
                value: g.cumulativeUsers,
                meta: `+${g.newUsers} new`,
              }))}
              color="#3b82f6"
              secondaryColor="#22c55e"
            />
          </div>
        </div>

        <div className="grid-2">
          <div className="glass-card">
            <div className="section-header-row">
              <h2 className="section-title">Muscle Group Volume Distribution</h2>
              <span className="text-xs text-muted">Top trained muscle groups</span>
            </div>
            <BarComparisonChart
              data={(overview.muscleGroupVolume || []).slice(0, 8).map((m) => ({
                label: m.muscleSlug,
                value: m.volumeKg,
              }))}
              valueSuffix=" kg"
              color="#8b5cf6"
              secondaryColor="#3b82f6"
            />
          </div>

          <div className="glass-card">
            <div className="section-header-row">
              <h2 className="section-title">Most Performed Exercises</h2>
              <span className="text-xs text-muted">Ranked by logged volume</span>
            </div>
            {(overview.topExercises || []).length === 0 ? (
              <div className="chart-empty-box" style={{ height: 180 }}>
                No synchronized exercise sets recorded yet.
              </div>
            ) : (
              <div className="activity-list">
                {(overview.topExercises || []).slice(0, 6).map((ex) => (
                  <div key={ex.exerciseName} className="pr-timeline-row">
                    <div className="pr-trophy-badge">{ex.primaryMuscleSlug.slice(0, 2).toUpperCase()}</div>
                    <div style={{ flex: 1 }}>
                      <div style={{ fontWeight: 700, fontSize: 13 }}>{ex.exerciseName}</div>
                      <div className="text-xs text-muted">
                        {ex.completedSets} sets · Max {ex.maxWeightKg} kg
                      </div>
                    </div>
                    <strong style={{ color: '#c4b5fd', fontSize: 13 }}>
                      {ex.totalVolumeKg.toLocaleString()} kg
                    </strong>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>
    );
  }

  // Primary Dashboard matching Reference Panel 3
  return (
    <div>
      <div className="page-header-row">
        <div>
          <h1 className="page-title">Welcome back, {adminName || 'Admin'}</h1>
          <p className="page-sub">Here's what's happening with your fitness community.</p>
        </div>
        <select
          aria-label="Dashboard date window"
          className="select"
          value={rangePreset}
          onChange={(e) => onChangeRangePreset(e.target.value as OverviewRangePreset)}
        >
          <option value="7d">Last 7 Days</option>
          <option value="30d">Last 30 Days</option>
          <option value="90d">Last 90 Days</option>
          <option value="all">All Time</option>
        </select>
      </div>

      {/* 5 KPI Cards matching Reference Panel 3 */}
      <div className="kpi-grid-5">
        <div className="kpi-tile">
          <div className="kpi-icon-badge" style={{ background: 'rgba(139,92,246,0.18)', color: '#c4b5fd' }}>
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
              <path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2" />
              <circle cx="9" cy="7" r="4" />
              <path d="M23 21v-2a4 4 0 0 0-3-3.87" />
              <path d="M16 3.13a4 4 0 0 1 0 7.75" />
            </svg>
          </div>
          <div className="kpi-value">
            <AnimatedMetric value={kpis.totalUsers} />
          </div>
          <div className="kpi-label">Total Users</div>
          <span className="kpi-foot-pill">{overview.syncStatus?.usersSynced24h || 0} synced 24h</span>
        </div>

        <div className="kpi-tile">
          <div className="kpi-icon-badge" style={{ background: 'rgba(34,197,94,0.18)', color: '#4ade80' }}>
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
              <polyline points="22 12 18 12 15 21 9 3 6 12 2 12" />
            </svg>
          </div>
          <div className="kpi-value">
            <AnimatedMetric value={kpis.activeUsers7d} />
          </div>
          <div className="kpi-label">Active Users</div>
          <span className="kpi-foot-pill">7d active</span>
        </div>

        <div className="kpi-tile">
          <div className="kpi-icon-badge" style={{ background: 'rgba(245,158,11,0.18)', color: '#fbbf24' }}>
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
              <circle cx="12" cy="12" r="10" />
              <line x1="12" y1="8" x2="12" y2="12" />
              <line x1="12" y1="16" x2="12.01" y2="16" />
            </svg>
          </div>
          <div className="kpi-value">
            <AnimatedMetric value={inactiveCount} />
          </div>
          <div className="kpi-label">Inactive Users</div>
          <span className="kpi-foot-pill" style={{ color: '#94a3b8' }}>7d+ quiet</span>
        </div>

        <div className="kpi-tile">
          <div className="kpi-icon-badge" style={{ background: 'rgba(59,130,246,0.18)', color: '#60a5fa' }}>
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
              <path d="M6 7v10M18 7v10M3 9v6M21 9v6M6 12h12" />
            </svg>
          </div>
          <div className="kpi-value">
            <AnimatedMetric value={kpis.totalWorkouts} />
          </div>
          <div className="kpi-label">Total Workouts</div>
          <span className="kpi-foot-pill">{kpis.totalVolumeKg.toLocaleString()} kg logged</span>
        </div>

        <div className="kpi-tile">
          <div className="kpi-icon-badge" style={{ background: 'rgba(168,85,247,0.2)', color: '#d8b4fe' }}>
            <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
              <path d="M8 21h8M12 17v4M7 4h10v4a5 5 0 0 1-10 0V4zM5 4H3v2a3 3 0 0 0 3 3M19 4h2v2a3 3 0 0 1-3 3" />
            </svg>
          </div>
          <div className="kpi-value">
            <AnimatedMetric value={totalPrs} />
          </div>
          <div className="kpi-label">Total PRs</div>
          <span className="kpi-foot-pill">{kpis.totalFoodEntries.toLocaleString()} meals tracked</span>
        </div>
      </div>

      {/* 3-Panel Middle Row: Recent User Activity | Activity Overview Chart | Recent Achievements */}
      <div className="overview-bento-3">
        <div className="glass-card">
          <div className="section-header-row">
            <h2 className="section-title">Recent User Activity</h2>
            <button type="button" className="link-btn" onClick={onViewAllUsers}>
              View All -&gt;
            </button>
          </div>
          {(overview.recentActivity || []).length === 0 ? (
            <div className="chart-empty-box" style={{ height: 180 }}>
              No recent athlete activity recorded in this window.
            </div>
          ) : (
            <div className="activity-list">
              {(overview.recentActivity || []).slice(0, 5).map((act, idx) => {
                const avatar = userPhotoById.get(act.userId);
                return (
                  <button
                    key={`${act.userId}-${act.timestampMs}-${idx}`}
                    type="button"
                    className="activity-item"
                    onClick={() => onSelectUser(act.userId)}
                  >
                    <div className="avatar-circle">
                      {avatar ? (
                        <img src={avatar} alt={act.userName} />
                      ) : (
                        act.userName.slice(0, 2).toUpperCase()
                      )}
                    </div>
                    <div style={{ flex: 1, minWidth: 0 }}>
                      <div style={{ fontWeight: 700, fontSize: 13 }}>{act.userName}</div>
                      <div
                        className="text-xs text-muted"
                        style={{ whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}
                      >
                        {act.title} · {act.meta}
                      </div>
                    </div>
                    <span className="text-xs text-muted">{formatRelativeAgo(act.timestampMs)}</span>
                  </button>
                );
              })}
            </div>
          )}
        </div>

        <div className="glass-card glass-card-glow">
          <div className="section-header-row">
            <h2 className="section-title">Activity Overview</h2>
            <select
              aria-label="Chart metric"
              className="select"
              style={{ padding: '5px 10px', fontSize: 12 }}
              value={activityChartMetric}
              onChange={(e) => setActivityChartMetric(e.target.value as 'workouts' | 'volume')}
            >
              <option value="workouts">Workouts</option>
              <option value="volume">Volume (kg)</option>
            </select>
          </div>
          <SparkAreaChart
            data={activitySeries}
            color="#8b5cf6"
            secondaryColor="#38bdf8"
            height={210}
            valueSuffix={activityChartMetric === 'workouts' ? '' : ' kg'}
          />
        </div>

        <div className="glass-card">
          <div className="section-header-row">
            <h2 className="section-title">Recent Achievements</h2>
          </div>
          {recentAchievements.length === 0 ? (
            <div className="chart-empty-box" style={{ height: 180 }}>
              PR breakthroughs and workout streak milestones appear automatically as athletes train.
            </div>
          ) : (
            <div className="activity-list">
              {recentAchievements.slice(0, 4).map((ach) => (
                <button
                  key={ach.id}
                  type="button"
                  className="achievement-card-item"
                  style={{ width: '100%', textAlign: 'left', cursor: 'pointer', color: 'inherit' }}
                  onClick={() => onSelectUser(ach.userId)}
                >
                  <div className="trophy-pill">{ach.type === 'pr' ? 'PR' : 'ST'}</div>
                  <div style={{ flex: 1, minWidth: 0 }}>
                    <div style={{ fontWeight: 700, fontSize: 13 }}>{ach.title}</div>
                    <div className="text-xs text-muted">
                      {ach.userName} · {formatRelativeAgo(ach.timestampMs)}
                    </div>
                  </div>
                </button>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Bottom Registered Athletes Quick Table */}
      <div className="glass-card">
        <div className="section-header-row">
          <div>
            <h2 className="section-title">Registered Athletes</h2>
            <div className="text-xs text-muted">Click any athlete to open their 3D anatomy & full training report</div>
          </div>
          <button type="button" className="link-btn" onClick={onViewAllUsers}>
            Manage All Users -&gt;
          </button>
        </div>

        {recentUsers.length === 0 ? (
          <div className="chart-empty-box" style={{ height: 100 }}>
            No registered athlete accounts yet.
          </div>
        ) : (
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th>Athlete</th>
                  <th>Status</th>
                  <th>Last Active</th>
                  <th>Workouts</th>
                  <th>PRs</th>
                  <th>Volume</th>
                  <th>Recent Activity</th>
                </tr>
              </thead>
              <tbody>
                {recentUsers.slice(0, 6).map((u) => {
                  const statusClass =
                    u.accountStatus === 'disabled'
                      ? 'disabled'
                      : u.isRecentlyActive === false
                      ? 'inactive'
                      : 'active';
                  const statusLabel =
                    u.accountStatus === 'disabled'
                      ? 'Disabled'
                      : u.isRecentlyActive === false
                      ? 'Inactive'
                      : 'Active';
                  return (
                    <tr
                      key={u.userId}
                      className="table-row-hover"
                      onClick={() => onSelectUser(u.userId)}
                    >
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          <div className="avatar-circle">
                            {u.photoUrl ? (
                              <img src={u.photoUrl} alt={u.displayName} />
                            ) : (
                              (u.displayName || 'U').slice(0, 2).toUpperCase()
                            )}
                          </div>
                          <div>
                            <div style={{ fontWeight: 700 }}>{u.displayName}</div>
                            <div className="text-xs text-muted">{u.email}</div>
                          </div>
                        </div>
                      </td>
                      <td>
                        <span className={`status-badge ${statusClass}`}>{statusLabel}</span>
                      </td>
                      <td className="text-muted">
                        {formatRelativeAgo(u.lastActivityAtMs || u.lastLoginAtMs)}
                      </td>
                      <td>{u.totalWorkouts}</td>
                      <td>{u.totalPrs ?? 0}</td>
                      <td>{u.totalVolumeKg.toLocaleString()} kg</td>
                      <td className="text-muted">{u.recentActivity || 'Synced telemetry'}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
