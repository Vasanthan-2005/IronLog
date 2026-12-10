import { FormEvent, useState } from 'react';
import { AdminSession, adminLogin } from '../api';
import { HoloCard } from './HoloCard';

export function LoginView({
  onSuccess,
}: {
  onSuccess: (session: AdminSession) => void;
}) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError('');
    setLoading(true);
    try {
      const session = await adminLogin(email.trim(), password);
      onSuccess(session);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Login failed.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="login-stage">
      <div className="login-hero-copy">
        <div className="telemetry-pill">
          <span className="pulse-dot" />
          <span>QUANTUM CLOUD COMMAND // v2.0</span>
        </div>
        <h1 className="login-headline">
          IRONLOG
          <span className="headline-accent"> MATRIX</span>
        </h1>
        <p className="login-subtitle">
          Real-time 3D biomechanical workload telemetry, athlete nutrition streams,
          and encrypted cloud synchronization oversight.
        </p>

        <div className="login-stat-chips">
          <div className="holo-chip">
            <span className="metric-label">Protocol</span>
            <strong>SCRYPT + HS256 RBAC</strong>
          </div>
          <div className="holo-chip">
            <span className="metric-label">Storage Engine</span>
            <strong>SQLite → Atlas Cluster</strong>
          </div>
        </div>
      </div>

      <HoloCard corners className="login-panel">
        <div className="login-panel-header">
          <div className="brand-mark brand-mark-lg">IL</div>
          <div>
            <div style={{ fontWeight: 800, fontSize: 18, letterSpacing: '0.04em' }}>
              COMMAND CLEARANCE
            </div>
            <div style={{ color: 'var(--text-secondary)', fontSize: 12.5 }}>
              Authorized Administrator Verification
            </div>
          </div>
        </div>

        <form onSubmit={handleSubmit} style={{ display: 'grid', gap: 16 }}>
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
            <div className="alert-error">
              {error}
            </div>
          )}

          <button className="btn btn-primary btn-glow" disabled={loading} type="submit">
            {loading ? 'AUTHENTICATING NODE...' : 'ENTER CONTROL MATRIX'}
          </button>
        </form>
      </HoloCard>
    </div>
  );
}
