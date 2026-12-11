import { FormEvent, Suspense, lazy, useState } from 'react';
import { AdminSession, adminLogin } from '../api';
import { HoloCard } from './HoloCard';

const LazyEquipmentCanvas = lazy(() =>
  import('./FitnessEquipmentCanvas').then((m) => ({ default: m.FitnessEquipmentCanvas })),
);

export function LoginView({
  onLoginSuccess,
  themeMode = 'dark',
}: {
  onLoginSuccess: (session: AdminSession) => void;
  themeMode?: 'dark' | 'light';
}) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [statusMsg, setStatusMsg] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    if (!email.trim() || !password) {
      setError('Administrator email and password are required.');
      return;
    }
    setLoading(true);
    setError(null);
    setStatusMsg('Verifying administrator credentials...');
    try {
      const session = await adminLogin(email.trim(), password, (msg) => setStatusMsg(msg));
      onLoginSuccess(session);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Sign-in failed.');
    } finally {
      setLoading(false);
      setStatusMsg(null);
    }
  }

  return (
    <div className="login-shell">
      <Suspense fallback={null}>
        <LazyEquipmentCanvas mode="hero" themeMode={themeMode} />
      </Suspense>

      <div className="login-stage">
        <div className="login-hero-copy">
          <div className="eyebrow">IRONLOG STRENGTH & BIOMETRICS PLATFORM</div>
          <h1 className="login-headline">
            PRECISION ATHLETE <span className="headline-accent">PERFORMANCE LAB</span>
          </h1>
          <p className="login-subtitle">
            Monitor real-time athlete tonnage, weighted/bodyweight/timed workloads, 3D muscular
            activation heatmaps, and cloud sync health from one athletic command console.
          </p>
          <div className="login-stat-chips">
            <div className="holo-chip">
              <span className="text-xs text-muted">LOAD ENGINE</span>
              <strong>Weighted · BW · Timed</strong>
            </div>
            <div className="holo-chip">
              <span className="text-xs text-muted">3D BIOMECHANICS</span>
              <strong>39 Muscle Sub-Regions</strong>
            </div>
            <div className="holo-chip">
              <span className="text-xs text-muted">CLOUD SYNC</span>
              <strong>SQLite → MongoDB</strong>
            </div>
          </div>
        </div>

        <HoloCard className="login-panel" corners>
          <div className="login-panel-header">
            <div className="brand-mark">IL</div>
            <div>
              <div style={{ fontWeight: 900, fontSize: 18, letterSpacing: '0.06em' }}>
                COACH & ADMIN PORTAL
              </div>
              <div className="text-xs text-muted">
                Authorized Performance Console Sign In
              </div>
            </div>
          </div>

          <form onSubmit={handleSubmit} className="stack-gap">
            <div className="field-group">
              <label className="field-label" htmlFor="admin-email">
                Administrator Email
              </label>
              <input
                id="admin-email"
                className="input"
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="admin@ironlog.app"
                autoComplete="username"
                disabled={loading}
              />
            </div>

            <div className="field-group">
              <label className="field-label" htmlFor="admin-password">
                Password
              </label>
              <input
                id="admin-password"
                className="input"
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="Enter administrator password"
                autoComplete="current-password"
                disabled={loading}
              />
            </div>

            {statusMsg && loading && <div className="text-xs text-muted">{statusMsg}</div>}
            {error && <div className="alert-error">{error}</div>}

            <button
              type="submit"
              className="btn btn-primary btn-glow"
              disabled={loading}
              style={{ marginTop: 4 }}
            >
              {loading ? 'Authenticating...' : 'Sign In to Athlete Lab'}
            </button>
          </form>
        </HoloCard>
      </div>
    </div>
  );
}
