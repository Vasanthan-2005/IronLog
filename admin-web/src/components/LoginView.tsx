import { FormEvent, useState } from 'react';
import { AdminSession, adminLogin, getSavedApiBase, setSavedApiBase } from '../api';

export function LoginView({
  onSuccess,
}: {
  onSuccess: (session: AdminSession, apiBase: string) => void;
}) {
  const [apiBase, setApiBase] = useState(getSavedApiBase());
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError('');
    setLoading(true);
    try {
      const cleanBase = apiBase.trim().replace(/\/+$/, '');
      setSavedApiBase(cleanBase);
      const session = await adminLogin(cleanBase, email.trim(), password);
      onSuccess(session, cleanBase);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Login failed.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'grid',
        placeItems: 'center',
        padding: 20,
      }}
    >
      <div
        className="glass-card"
        style={{ width: '100%', maxWidth: 430, padding: 32 }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 12, marginBottom: 22 }}>
          <div className="brand-mark">IL</div>
          <div>
            <div style={{ fontWeight: 800, fontSize: 18 }}>IRONLOG ADMIN</div>
            <div style={{ color: 'var(--text-secondary)', fontSize: 12.5 }}>
              Futuristic Cloud Telemetry &amp; Athlete Oversight
            </div>
          </div>
        </div>

        <form onSubmit={handleSubmit} style={{ display: 'grid', gap: 14 }}>
          <div>
            <label className="metric-label" style={{ display: 'block', marginBottom: 6 }}>
              Backend API Endpoint
            </label>
            <input
              className="input"
              type="url"
              required
              value={apiBase}
              onChange={(e) => setApiBase(e.target.value)}
              placeholder="http://localhost:8787"
            />
          </div>

          <div>
            <label className="metric-label" style={{ display: 'block', marginBottom: 6 }}>
              Administrator Email
            </label>
            <input
              className="input"
              type="email"
              required
              autoFocus
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="admin@ironlog.local"
            />
          </div>

          <div>
            <label className="metric-label" style={{ display: 'block', marginBottom: 6 }}>
              Administrator Password
            </label>
            <input
              className="input"
              type="password"
              required
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="••••••••••••"
            />
          </div>

          {error && (
            <div
              style={{
                background: 'rgba(239, 68, 68, 0.14)',
                border: '1px solid rgba(239, 68, 68, 0.35)',
                borderRadius: 10,
                padding: '10px 12px',
                fontSize: 13,
                color: '#fca5a5',
              }}
            >
              {error}
            </div>
          )}

          <button className="btn btn-primary" disabled={loading} type="submit">
            {loading ? 'Verifying Clearance...' : 'Access Control Matrix'}
          </button>
        </form>
      </div>
    </div>
  );
}
