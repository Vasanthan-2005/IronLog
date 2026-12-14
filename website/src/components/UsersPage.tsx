import React, { useCallback, useEffect, useState } from 'react';
import { ArrowDownUp, ChevronLeft, ChevronRight, Search } from 'lucide-react';
import {
  AdminAuthRevokedError,
  AdminUsersListResponse,
  AdminUserSummaryExtended,
  fetchAdminUserDetail,
  fetchAdminUsers,
  PaginationMeta,
} from '../api';
import { HoloCard } from './HoloCard';
import { getSwrCache, makeCacheKey, setSwrCache } from '../swrCache';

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
    const cacheKey = makeCacheKey('users', query.trim(), status, sortBy, sortDir, rangeWindow, page);
    const cached = getSwrCache<AdminUsersListResponse>(cacheKey);
    if (cached) {
      setUsers(cached.users);
      setPagination(cached.pagination);
      setLoading(false);
    } else {
      setLoading(true);
    }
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
      setSwrCache(cacheKey, res);
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        onAuthExpired();
        return;
      }
      if (!cached) {
        setError(err instanceof Error ? err.message : 'Unable to load athletes.');
      }
    } finally {
      setLoading(false);
    }
  }, [token, query, status, sortBy, sortDir, rangeWindow, page, onAuthExpired]);

  useEffect(() => {
    const delay = query.trim().length > 0 ? 140 : 0;
    if (delay === 0) {
      void load();
      return;
    }
    const timer = window.setTimeout(() => {
      void load();
    }, delay);
    return () => window.clearTimeout(timer);
  }, [load, query]);

  const prefetchUser = useCallback(
    (userId: string) => {
      const key = makeCacheKey('user-detail', userId, '3m', '', '', 1, 1);
      if (getSwrCache(key)) return;
      const nowMs = Date.now();
      void fetchAdminUserDetail(token, userId, {
        fromMs: nowMs - 90 * 86400 * 1000,
        toMs: nowMs,
        limit: 12,
        weekStartDay: 7,
      })
        .then((d) => {
          setSwrCache(key, d);
          setSwrCache(makeCacheKey('user-detail-modal', userId, '3m'), d);
        })
        .catch(() => {});
    },
    [token],
  );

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
          <div className="icon-input-wrap" style={{ minWidth: 230 }}>
            <span className="icon-input-prefix" aria-hidden="true">
              <Search size={15} />
            </span>
            <input
              type="search"
              className="input-cosmic"
              style={{ padding: '9px 12px 9px 36px', fontSize: 13 }}
              placeholder="Search name, email, or ID..."
              value={query}
              onChange={(e) => {
                setPage(1);
                setQuery(e.target.value);
              }}
            />
          </div>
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
            style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
            onClick={() => setSortDir((d) => (d === 'desc' ? 'asc' : 'desc'))}
          >
            <ArrowDownUp size={13} />
            <span>{sortDir === 'desc' ? 'Desc' : 'Asc'}</span>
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

      <HoloCard glow interactive={false}>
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
                      onMouseEnter={() => prefetchUser(u.userId)}
                      onFocus={() => prefetchUser(u.userId)}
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
              style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}
              disabled={pagination.page <= 1}
              onClick={() => setPage((p) => Math.max(1, p - 1))}
            >
              <ChevronLeft size={14} /> Previous
            </button>
            <button
              type="button"
              className="nav-pill"
              style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}
              disabled={pagination.page >= pagination.totalPages}
              onClick={() => setPage((p) => p + 1)}
            >
              Next <ChevronRight size={14} />
            </button>
          </div>
        </div>
      </HoloCard>
    </div>
  );
}
