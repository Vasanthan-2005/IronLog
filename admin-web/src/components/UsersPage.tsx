import { useEffect, useState } from 'react';
import { AdminUsersListResponse, fetchAdminUsers } from '../api';
import { HoloCard } from './HoloCard';

export function UsersPage({
  token,
  onSelectUser,
}: {
  token: string;
  onSelectUser: (userId: string) => void;
}) {
  const [query, setQuery] = useState('');
  const [debouncedQ, setDebouncedQ] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [page, setPage] = useState(1);
  const [data, setData] = useState<AdminUsersListResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    const id = window.setTimeout(() => {
      setPage(1);
      setDebouncedQ(query);
    }, 240);
    return () => window.clearTimeout(id);
  }, [query]);

  useEffect(() => {
    let active = true;
    setLoading(true);
    setError('');
    fetchAdminUsers(token, {
      q: debouncedQ,
      status: statusFilter,
      page,
      limit: 15,
    })
      .then((res) => {
        if (active) setData(res);
      })
      .catch((err) => {
        if (active) {
          setError(err instanceof Error ? err.message : 'Failed to load users.');
        }
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [token, debouncedQ, statusFilter, page]);

  return (
    <div>
      <div style={{ marginBottom: 18 }}>
        <h1 style={{ margin: 0, fontSize: 24, fontWeight: 800 }}>
          Registered Users
        </h1>
        <div style={{ color: 'var(--text-secondary)', fontSize: 13 }}>
          Click any athlete to inspect synchronized workouts, exercise progression, nutrition logs &amp; activity trends
        </div>
      </div>

      <div
        className="glass-card"
        style={{
          padding: 16,
          marginBottom: 16,
          display: 'flex',
          gap: 12,
          flexWrap: 'wrap',
          alignItems: 'center',
        }}
      >
        <div style={{ flex: '2 1 260px' }}>
          <input
            className="input"
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search by name, email, or user ID..."
          />
        </div>
        <div style={{ flex: '1 1 160px', maxWidth: 200 }}>
          <select
            className="select"
            value={statusFilter}
            onChange={(e) => {
              setPage(1);
              setStatusFilter(e.target.value);
            }}
          >
            <option value="all">All Accounts</option>
            <option value="active">Active</option>
            <option value="disabled">Disabled</option>
          </select>
        </div>
      </div>

      {error ? (
        <div className="glass-card" style={{ padding: 24, color: '#fca5a5' }}>
          {error}
        </div>
      ) : (
      <HoloCard corners interactive={false} style={{ padding: 0, overflow: 'hidden' }}>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Name &amp; Email</th>
                  <th>Registered</th>
                  <th>Last Sync</th>
                  <th>Workouts</th>
                  <th>Food Logs</th>
                  <th>Volume / Time</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {loading && !data ? (
                  <tr>
                    <td colSpan={7} style={{ textAlign: 'center', padding: 32 }}>
                      Loading athletes...
                    </td>
                  </tr>
                ) : !data || data.users.length === 0 ? (
                  <tr>
                    <td
                      colSpan={7}
                      style={{ textAlign: 'center', padding: 32, color: 'var(--text-muted)' }}
                    >
                      No matching registered users found.
                    </td>
                  </tr>
                ) : (
                  data.users.map((u) => (
                    <tr
                      key={u.userId}
                      className="clickable-row"
                      onClick={() => onSelectUser(u.userId)}
                    >
                      <td>
                        <div style={{ fontWeight: 700 }}>{u.displayName}</div>
                        <div style={{ fontSize: 12, color: 'var(--text-secondary)' }}>
                          {u.email}
                        </div>
                      </td>
                      <td>
                        {u.registeredAtMs
                          ? new Date(u.registeredAtMs).toLocaleDateString()
                          : '—'}
                      </td>
                      <td>
                        {u.lastSyncAtMs
                          ? new Date(u.lastSyncAtMs).toLocaleString()
                          : 'Never'}
                      </td>
                      <td>{u.totalWorkouts}</td>
                      <td>{u.totalFoodEntries}</td>
                      <td>
                        <div>{u.totalVolumeKg.toLocaleString()} kg</div>
                        <div style={{ fontSize: 11.5, color: 'var(--text-secondary)' }}>
                          {u.totalRepsWorkload} BW reps · {u.totalTimedDurationSeconds}s
                        </div>
                      </td>
                      <td>
                        <span
                          className={`badge ${
                            u.accountStatus === 'active'
                              ? 'badge-active'
                              : 'badge-warn'
                          }`}
                        >
                          {u.accountStatus}
                        </span>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>

          {data && (
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                padding: '12px 16px',
                borderTop: '1px solid var(--border-glass)',
                fontSize: 13,
                color: 'var(--text-secondary)',
              }}
            >
              <span>
                Page {data.pagination.page} of {data.pagination.totalPages} ·{' '}
                {data.pagination.total} user(s)
              </span>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  className="btn btn-secondary"
                  disabled={page <= 1}
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                >
                  Previous
                </button>
                <button
                  className="btn btn-secondary"
                  disabled={page >= data.pagination.totalPages}
                  onClick={() => setPage((p) => p + 1)}
                >
                  Next
                </button>
              </div>
            </div>
          )}
        </HoloCard>
      )}
    </div>
  );
}
