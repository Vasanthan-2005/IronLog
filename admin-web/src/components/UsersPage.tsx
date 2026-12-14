import React, { useCallback, useEffect, useState } from 'react';
import {
  AdminAuthRevokedError,
  AdminUserSummaryExtended,
  fetchAdminUsers,
  PaginationMeta,
} from '../api';

function formatDateTime(ms?: number | null): string {
  if (!ms) return 'Never';
  const d = new Date(ms);
  return `${d.toLocaleDateString()} · ${d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}`;
}

export function UsersPage({
  token,
  onSelectUser,
  onAuthExpired,
}: {
  token: string;
  onSelectUser: (userId: string) => void;
  onAuthExpired: () => void;
}) {
  const [query, setQuery] = useState('');
  const [status, setStatus] = useState('all');
  const [sortBy, setSortBy] = useState('registered');
  const [sortDir, setSortDir] = useState<'asc' | 'desc'>('desc');
  const [rangeWindow, setRangeWindow] = useState<'all' | '7d' | '30d' | '90d'>('all');
  const [page, setPage] = useState(1);
  const [users, setUsers] = useState<AdminUserSummaryExtended[]>([]);
  const [pagination, setPagination] = useState<PaginationMeta>({
    page: 1,
    limit: 12,
    total: 0,
    totalPages: 1,
  });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const load = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const now = Date.now();
      const dayMs = 86400 * 1000;
      const fromMs =
        rangeWindow === '7d'
          ? now - 7 * dayMs
          : rangeWindow === '30d'
          ? now - 30 * dayMs
          : rangeWindow === '90d'
          ? now - 90 * dayMs
          : null;

      const res = await fetchAdminUsers(token, {
        q: query.trim(),
        status,
        sortBy,
        sortDir,
        fromMs,
        page,
        limit: 12,
      });
      setUsers(res.users);
      setPagination(res.pagination);
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        onAuthExpired();
        return;
      }
      setError(err instanceof Error ? err.message : 'Unable to load athletes.');
    } finally {
      setLoading(false);
    }
  }, [token, query, status, sortBy, sortDir, rangeWindow, page, onAuthExpired]);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      void load();
    }, 180);
    return () => window.clearTimeout(timer);
  }, [load]);

  return (
    <div>
      <div className="page-header-row">
        <div>
          <h1 className="page-title">User Management</h1>
          <p className="page-sub">
            {pagination.total} registered athlete account(s) synced with IronLog Cloud.
          </p>
        </div>

        <div className="toolbar-row">
          <input
            type="search"
            className="input"
            placeholder="Search name, email, or ID..."
            value={query}
            onChange={(e) => {
              setPage(1);
              setQuery(e.target.value);
            }}
            style={{ minWidth: 220 }}
          />
          <select
            className="select"
            value={status}
            onChange={(e) => {
              setPage(1);
              setStatus(e.target.value);
            }}
          >
            <option value="all">All Accounts</option>
            <option value="recently_active">Active (7d)</option>
            <option value="inactive">Inactive (7d+)</option>
            <option value="disabled">Disabled</option>
          </select>
          <select
            className="select"
            value={rangeWindow}
            onChange={(e) => {
              setPage(1);
              setRangeWindow(e.target.value as 'all' | '7d' | '30d' | '90d');
            }}
          >
            <option value="all">All Activity Dates</option>
            <option value="7d">Active Last 7 Days</option>
            <option value="30d">Active Last 30 Days</option>
            <option value="90d">Active Last 90 Days</option>
          </select>
          <select
            className="select"
            value={sortBy}
            onChange={(e) => {
              setPage(1);
              setSortBy(e.target.value);
            }}
          >
            <option value="registered">Sort: Registration Date</option>
            <option value="lastActive">Sort: Last Active</option>
            <option value="workouts">Sort: Total Workouts</option>
            <option value="prs">Sort: Total PRs</option>
            <option value="volume">Sort: Total Volume</option>
            <option value="name">Sort: Name</option>
          </select>
          <button
            type="button"
            className="nav-pill"
            onClick={() => setSortDir((d) => (d === 'desc' ? 'asc' : 'desc'))}
          >
            {sortDir === 'desc' ? 'Desc' : 'Asc'}
          </button>
        </div>
      </div>

      {error && (
        <div
          className="glass-card"
          style={{
            marginBottom: 16,
            borderColor: 'rgba(239, 68, 68, 0.4)',
            color: '#fca5a5',
          }}
        >
          {error}
        </div>
      )}

      <div className="glass-card glass-card-glow">
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Athlete</th>
                <th>Registered</th>
                <th>Last Active</th>
                <th>Status</th>
                <th>Workouts</th>
                <th>PRs</th>
                <th>Total Volume</th>
                <th>Recent Activity</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={8} className="text-muted" style={{ padding: 28, textAlign: 'center' }}>
                    Loading synchronized athlete profiles...
                  </td>
                </tr>
              ) : users.length === 0 ? (
                <tr>
                  <td colSpan={8} className="text-muted" style={{ padding: 28, textAlign: 'center' }}>
                    No athletes match your filters.
                  </td>
                </tr>
              ) : (
                users.map((u) => {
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
                        <div style={{ display: 'flex', alignItems: 'center', gap: 11 }}>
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
                      <td className="text-muted">{new Date(u.registeredAtMs).toLocaleDateString()}</td>
                      <td className="text-muted">
                        {formatDateTime(u.lastActivityAtMs || u.lastLoginAtMs)}
                      </td>
                      <td>
                        <span className={`status-badge ${statusClass}`}>{statusLabel}</span>
                      </td>
                      <td>{u.totalWorkouts}</td>
                      <td>{u.totalPrs ?? 0}</td>
                      <td>{u.totalVolumeKg.toLocaleString()} kg</td>
                      <td className="text-muted">{u.recentActivity || 'Synced'}</td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            marginTop: 16,
            paddingTop: 14,
            borderTop: '1px solid var(--border-subtle)',
          }}
        >
          <span className="text-xs text-muted">
            Page {pagination.page} of {pagination.totalPages} · {pagination.total} users
          </span>
          <div className="toolbar-row">
            <button
              type="button"
              className="nav-pill"
              disabled={pagination.page <= 1}
              onClick={() => setPage((p) => Math.max(1, p - 1))}
            >
              Previous
            </button>
            <button
              type="button"
              className="nav-pill"
              disabled={pagination.page >= pagination.totalPages}
              onClick={() => setPage((p) => p + 1)}
            >
              Next
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
