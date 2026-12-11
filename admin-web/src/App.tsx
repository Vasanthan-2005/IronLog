import { Suspense, lazy, useCallback, useEffect, useState } from 'react';
import {
  ADMIN_API_BASE_URL,
  AdminOverviewResponse,
  AdminSession,
  fetchAdminOverview,
  loadSavedAdminSession,
  saveAdminSession,
} from './api';
import { LoginView } from './components/LoginView';
import { OverviewPage } from './components/OverviewPage';
import { UsersPage } from './components/UsersPage';
import { UserDetailPage } from './components/UserDetailPage';

const LazyEquipmentCanvas = lazy(() =>
  import('./components/FitnessEquipmentCanvas').then((m) => ({ default: m.FitnessEquipmentCanvas })),
);

type Route =
  | { view: 'overview' }
  | { view: 'users' }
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

  const loadOverview = useCallback(async (tok: string) => {
    setLoadingOverview(true);
    setOverviewError(null);
    try {
      const data = await fetchAdminOverview(tok);
      setOverview(data);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Failed to load telemetry.';
      if (msg.toLowerCase().includes('authorization') || msg.includes('401') || msg.includes('403')) {
        saveAdminSession(null);
        setSession(null);
      } else {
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
    saveAdminSession(null);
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
          {route.view === 'userDetail' && (
            <span className="nav-pill active">Athlete Profile</span>
          )}
        </nav>

        <div className="row-wrap" style={{ alignItems: 'center' }}>
          <button
            type="button"
            className="btn btn-secondary btn-xs"
            onClick={() => setThemeMode((m) => (m === 'dark' ? 'light' : 'dark'))}
          >
            {themeMode === 'dark' ? 'Light Mode' : 'Dark Mode'}
          </button>
          <span className="text-xs text-muted">{session.admin.email}</span>
          <button type="button" className="btn btn-secondary btn-xs" onClick={handleLogout}>
            Sign Out
          </button>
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
      </main>
    </div>
  );
}
