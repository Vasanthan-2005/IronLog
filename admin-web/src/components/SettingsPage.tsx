import { ADMIN_API_BASE_URL, AdminSession } from '../api';
import { HoloCard } from './HoloCard';

export function SettingsPage({
  session,
  themeMode,
  onToggleTheme,
  onLogout,
}: {
  session: AdminSession;
  themeMode: 'dark' | 'light';
  onToggleTheme: () => void;
  onLogout: () => void;
}) {
  return (
    <div className="stack-gap-lg">
      <div className="page-header-row">
        <div>
          <div className="eyebrow">CONSOLE CONFIGURATION</div>
          <h2 className="page-title">Settings &amp; Account</h2>
          <p className="text-muted text-sm" style={{ margin: '4px 0 0' }}>
            Direct account identity overview, theme preferences, and session security controls.
          </p>
        </div>
      </div>

      <div className="chart-grid">
        <HoloCard corners>
          <div className="section-head">
            <div>
              <div className="card-title">Administrator Account Details</div>
              <div className="text-xs text-muted">Active persistent session · Auto-renews transparently</div>
            </div>
            <span className="badge badge-active">Signed In</span>
          </div>
          <div className="stack-gap" style={{ marginTop: 10 }}>
            <div className="kv-row">
              <span className="text-muted">Administrator Email</span>
              <strong>{session.admin.email}</strong>
            </div>
            <div className="kv-row">
              <span className="text-muted">Role Scope</span>
              <strong style={{ textTransform: 'uppercase' }}>{session.admin.role}</strong>
            </div>
            <div className="kv-row">
              <span className="text-muted">Cloud Backend Endpoint</span>
              <code>{ADMIN_API_BASE_URL}</code>
            </div>
            <div className="kv-row">
              <span className="text-muted">Session Persistence</span>
              <strong>Permanent (until manual Log Out)</strong>
            </div>
          </div>
        </HoloCard>

        <HoloCard corners>
          <div className="section-head">
            <div>
              <div className="card-title">Appearance &amp; Platform Policy</div>
              <div className="text-xs text-muted">Visual mode &amp; biomechanical calculation defaults</div>
            </div>
          </div>
          <div className="stack-gap" style={{ marginTop: 10 }}>
            <div className="kv-row">
              <div>
                <div style={{ fontWeight: 700 }}>Studio Visual Theme</div>
                <div className="text-xs text-muted">Synchronizes charts and 3D anatomy lighting</div>
              </div>
              <button type="button" className="btn btn-secondary" onClick={onToggleTheme}>
                Switch to {themeMode === 'dark' ? 'Light Studio' : 'Dark Obsidian'}
              </button>
            </div>
            <div className="kv-row">
              <span className="text-muted">3D Anatomy Gender Source</span>
              <strong>Automatic from Athlete Profile</strong>
            </div>
            <div className="kv-row">
              <span className="text-muted">Sync Architecture</span>
              <strong>Event-Driven SQLite → MongoDB</strong>
            </div>
          </div>
        </HoloCard>
      </div>

      <HoloCard>
        <div className="section-head">
          <div>
            <div className="card-title">Session Security</div>
            <div className="text-xs text-muted">
              You stay permanently logged in across browser reloads until clicking Log Out here.
            </div>
          </div>
          <button type="button" className="btn btn-danger-text" onClick={onLogout}>
            Log Out
          </button>
        </div>
      </HoloCard>
    </div>
  );
}
