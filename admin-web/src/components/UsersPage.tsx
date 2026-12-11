import { useEffect, useState } from 'react';
import { AdminUsersListResponse, fetchAdminUsers } from '../api';
import { HoloCard } from './HoloCard';

function formatDate(ms: number | null) {
  if (!ms) return '—';
  return new Date(ms).toLocaleDateString(undefined, {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
  });
}

function initialsOf(name: string, email: string) {
  const src = (name || email || 'AT').trim();
  const parts = src.split(/\s+/);
  if (parts.length >= 2) return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
  return src.slice(0, 2).toUpperCase();
}

export function UsersPage({
  token,
  onSelectUser,
}: {
  token: string;
  onSelectUser: (userId: string) => void;
}) {
  const [search, setSearch] = useState('');
  const [debounced, setDebounced] = useState('');
  const [status, setStatus] = useState('all');
  const [page, setPage] = useState(1);
  const [data, setData] = useState<AdminUsersListResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const id = window.setTimeout(() => {
      setDebounced(search);
      setPage(1);
    }, 260);
    return () => window.clearTimeout(id);
  }, [search]);

  useEffect(() => {
    let cancelled = false;
    setLoading(true);
    setError(null);
    fetchAdminUsers(token, { q: debounced, status, page, limit: 15 })
      .then((res) => {
        if (!cancelled) setData(res);
      })
      .catch((err) => {
        if (!cancelled) setError(err instanceof Error ? err.message : 'Failed to load athletes.');
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [token, debounced, status, page]);

  return (
    <div className="stack-gap-lg">
      <div className="page-header-row">
        <div>
          <div className="eyebrow">ATHLETE ROSTER</div>
          <h2 className="page-title">Athletes &amp; Cloud Accounts</h2>
          <p className="text-muted text-sm" style={{ margin: '4px 0 0' }}>
            Search and open any athlete profile to inspect their interactive 3D anatomy &amp; training analytics.
          </p>
        </div>
        {data && <span className="badge badge-cyan">{data.pagination.total} total athletes</span>}
      </div>

      <HoloCard>
        <div className="row-wrap">
          <input
            className="input"
            style={{ flex: 2, minWidth: 220 }}
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search by athlete name, email, or user ID..."
          />
          <select
            className="select"
            style={{ width: 170 }}
            value={status}
            onChange={(e) => {
              setStatus(e.target.value);
              setPage(1);
            }}
          >
            <option value="all">All Statuses</option>
            <option value="active">Active</option>
            <option value="disabled">Disabled</option>
          </select>
        </div>
      </HoloCard>

      {error && <div className="alert-error">{error}</div>}

      <HoloCard>
        {loading && !data ? (
          <div className="chart-empty-box" style={{ height: 140 }}>
            Loading athletes from MongoDB...
          </div>
        ) : (data?.users.length ?? 0) === 0 ? (
          <div className="chart-empty-box" style={{ height: 140 }}>
            No athletes match your filter criteria.
          </div>
        ) : (
          <>
            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>Athlete</th>
                    <th>Workouts</th>
                    <th>Volume</th>
                    <th>Food Logs</th>
                    <th>Last Sync</th>
                    <th>Registered</th>
                    <th>Status</th>
                  </tr>
                </thead>
                <tbody>
                  {data!.users.map((u) => (
                    <tr
                      key={u.userId}
                      className="clickable-row"
                      onClick={() => onSelectUser(u.userId)}
                    >
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          <div className="avatar-badge">{initialsOf(u.displayName, u.email)}</div>
                          <div>
                            <div style={{ fontWeight: 700 }}>{u.displayName}</div>
                            <div className="text-xs text-muted">{u.email}</div>
                          </div>
                        </div>
                      </td>
                      <td style={{ fontWeight: 700 }}>{u.totalWorkouts}</td>
                      <td>{u.totalVolumeKg.toLocaleString()} kg</td>
                      <td>{u.totalFoodEntries}</td>
                      <td className="text-muted">{formatDate(u.lastSyncAtMs)}</td>
                      <td className="text-muted">{formatDate(u.registeredAtMs)}</td>
                      <td>
                        <span
                          className={`badge ${
                            u.accountStatus === 'disabled' ? 'badge-warn' : 'badge-active'
                          }`}
                        >
                          {u.accountStatus || 'active'}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <div className="pagination-bar">
              <div className="text-xs text-muted">
                Page {data!.pagination.page} of {data!.pagination.totalPages} ({data!.pagination.total}{' '}
                athletes)
              </div>
              <div className="row-wrap">
                <button
                  type="button"
                  className="btn btn-secondary btn-xs"
                  disabled={page <= 1}
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                >
                  Previous
                </button>
                <button
                  type="button"
                  className="btn btn-secondary btn-xs"
                  disabled={page >= data!.pagination.totalPages}
                  onClick={() => setPage((p) => p + 1)}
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
}
