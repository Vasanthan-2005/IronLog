import { useState, useEffect, useCallback, Suspense, lazy } from 'react';
import {
  ADMIN_API_BASE_URL,
  AdminAuthRevokedError,
  AdminOverviewResponse,
  AdminSession,
  adminLogout,
  fetchAdminOverview,
  loadSavedAdminSession,
  refreshAdminSession,
  saveAdminSession,
  subscribeAdminSession,
} from './api';
import { LoginView } from './components/LoginView';
import { OverviewPage } from './components/OverviewPage';
import { UsersPage } from './components/UsersPage';
import { UserDetailPage } from './components/UserDetailPage';
import { ReportsPage } from './components/ReportsPage';
import { SettingsPage } from './components/SettingsPage';

const LazyEquipmentCanvas = lazy(() =>
  import('./components/FitnessEquipmentCanvas').then((m) => ({ default: m.FitnessEquipmentCanvas })),
);

type Route =
  | { view: 'overview' }
  | { view: 'users' }
  | { view: 'reports' }
  | { view: 'settings' }
  | { view: 'userDetail'; userId: string };

export function App() {
  const [session, setSession] = useState<AdminSession | null>(() => loadSavedAdminSession());
  const [themeMode, setThemeMode] = useState<'dark' | 'light'>(() => {
    const saved = window.localStorage.getItem('ironlog_admin_theme');
    return saved === 'light' ? 'light' : 'dark';
  });
  const [route, setRoute] = useState<Route>({ view: 'overview' });
  const [overview, setOverview] = useState<AdminOverviewResponse | null>(null);
  const [loadingOverview, setLoadingOverview] = useState(false);
  const [overviewError, setOverviewError] = useState<string | null>(null);

  useEffect(() => {
    document.documentElement.dataset.theme = themeMode;
    window.localStorage.setItem('ironlog_admin_theme', themeMode);
  }, [themeMode]);

  useEffect(() => {
    return subscribeAdminSession((updated) => {
      setSession(updated);
    });
  }, []);

  useEffect(() => {
    const cur = loadSavedAdminSession();
    if (cur?.refreshToken && cur.expiresAtMs - 120_000 <= Date.now()) {
      void refreshAdminSession();
    }
  }, []);

  const loadOverview = useCallback(async (tok: string) => {
    setLoadingOverview(true);
    setOverviewError(null);
    try {
      const data = await fetchAdminOverview(tok);
      setOverview(data);
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        saveAdminSession(null);
        setSession(null);
      } else {
        const msg = err instanceof Error ? err.message : 'Failed to load telemetry.';
        setOverviewError(msg);
      }
    } finally {
      setLoadingOverview(false);
    }
  }, []);

  useEffect(() => {
    if (session?.accessToken) {
      void loadOverview(session.accessToken);
    }
  }, [session?.accessToken, loadOverview]);

  const handleLogin = (newSession: AdminSession) => {
    saveAdminSession(newSession);
    setSession(newSession);
    setRoute({ view: 'overview' });
  };

  const handleLogout = () => {
    const rt = session?.refreshToken;
    void adminLogout(rt);
    setSession(null);
    setOverview(null);
    setRoute({ view: 'overview' });
  };

  if (!session) {
    return (
      <>
        <button
          type="button"
          className="theme-float-btn"
          onClick={() => setThemeMode((m) => (m === 'dark' ? 'light' : 'dark'))}
          title="Toggle Dark / Light Mode"
        >
          {themeMode === 'dark' ? 'Light Studio' : 'Dark Obsidian'}
        </button>
        <LoginView onLoginSuccess={handleLogin} themeMode={themeMode} />
      </>
    );
  }

  return (
    <div className="app-shell">
      <Suspense fallback={null}>
        <LazyEquipmentCanvas mode="ambient" themeMode={themeMode} />
      </Suspense>

      <header className="topbar">
        <div className="brand-block">
          <div className="brand-mark">IL</div>
          <div>
            <div style={{ fontWeight: 900, letterSpacing: '0.07em', fontSize: 15 }}>
              IRONLOG LAB
            </div>
            <div className="text-xs text-muted">
              Performance Cloud · {ADMIN_API_BASE_URL.replace(/^https?:\/\//, '')}
            </div>
          </div>
        </div>

        <nav className="nav-pills">
          <button
            type="button"
            className={`nav-pill ${route.view === 'overview' ? 'active' : ''}`}
            onClick={() => setRoute({ view: 'overview' })}
          >
            Gym Floor
          </button>
          <button
            type="button"
            className={`nav-pill ${route.view === 'users' ? 'active' : ''}`}
            onClick={() => setRoute({ view: 'users' })}
          >
            Athletes
          </button>
          <button
            type="button"
            className={`nav-pill ${route.view === 'reports' ? 'active' : ''}`}
            onClick={() => setRoute({ view: 'reports' })}
          >
            Reports
          </button>
          <button
            type="button"
            className={`nav-pill ${route.view === 'settings' ? 'active' : ''}`}
            onClick={() => setRoute({ view: 'settings' })}
          >
            Settings
          </button>
          {route.view === 'userDetail' && (
            <span className="nav-pill active">Athlete Profile</span>
          )}
        </nav>

        <div className="row-wrap" style={{ alignItems: 'center' }}>
          <span className="badge badge-cyan">{session.admin.email}</span>
        </div>
      </header>

      <main className="main-content">
        {route.view === 'overview' && (
          <>
            {overviewError && (
              <div className="alert-error" style={{ marginBottom: 16 }}>
                {overviewError}
              </div>
            )}
            {loadingOverview && !overview ? (
              <div className="glass-card" style={{ padding: 28, textAlign: 'center' }}>
                Connecting to MongoDB performance telemetry...
              </div>
            ) : overview ? (
              <OverviewPage
                data={overview}
                onSelectUser={(userId) => setRoute({ view: 'userDetail', userId })}
                onRefresh={() => void loadOverview(session.accessToken)}
                onNavigateUsers={() => setRoute({ view: 'users' })}
                onNavigateReports={() => setRoute({ view: 'reports' })}
              />
            ) : null}
          </>
        )}

        {route.view === 'users' && (
          <UsersPage
            token={session.accessToken}
            onSelectUser={(userId) => setRoute({ view: 'userDetail', userId })}
          />
        )}

        {route.view === 'userDetail' && (
          <UserDetailPage
            token={session.accessToken}
            userId={route.userId}
            themeMode={themeMode}
            onBack={() => setRoute({ view: 'users' })}
          />
        )}

        {route.view === 'reports' && overview && <ReportsPage data={overview} />}

        {route.view === 'settings' && (
          <SettingsPage
            session={session}
            themeMode={themeMode}
            onToggleTheme={() => setThemeMode((m) => (m === 'dark' ? 'light' : 'dark'))}
            onLogout={handleLogout}
          />
        )}
      </main>
    </div>
  );
}
