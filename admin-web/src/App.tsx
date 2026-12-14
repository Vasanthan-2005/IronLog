import React, { useCallback, useEffect, useState } from 'react';
import {
  adminLogout,
  AdminAuthRevokedError,
  AdminOverviewExtended,
  AdminSession,
  AdminSoundPreferences,
  AdminUserSummaryExtended,
  fetchAdminOverview,
  fetchAdminPreferences,
  fetchAdminUsers,
  loadLocalSoundPreferences,
  loadSavedAdminSession,
  refreshAdminSession,
  saveAdminSession,
  subscribeAdminSession,
} from './api';
import { LandingView } from './components/LandingView';
import { LoginView } from './components/LoginView';
import { OverviewPage, OverviewRangePreset } from './components/OverviewPage';
import { UsersPage } from './components/UsersPage';
import { UserDetailPage } from './components/UserDetailPage';
import { SettingsPage } from './components/SettingsPage';

type Route =
  | { name: 'dashboard' }
  | { name: 'users' }
  | { name: 'analytics' }
  | { name: 'achievements' }
  | { name: 'settings' }
  | { name: 'user-detail'; userId: string };

const THEME_KEY = 'ironlog_admin_theme';

function presetToBounds(preset: OverviewRangePreset): { fromMs: number | null; toMs: number | null } {
  const now = Date.now();
  const day = 86400 * 1000;
  switch (preset) {
    case '7d':
      return { fromMs: now - 7 * day, toMs: now };
    case '30d':
      return { fromMs: now - 30 * day, toMs: now };
    case '90d':
      return { fromMs: now - 90 * day, toMs: now };
    case 'all':
    default:
      return { fromMs: null, toMs: null };
  }
}

export function App() {
  const [session, setSession] = useState<AdminSession | null>(() => loadSavedAdminSession());
  const [unauthView, setUnauthView] = useState<'landing' | 'login'>('landing');
  const [route, setRoute] = useState<Route>({ name: 'dashboard' });
  const [sidebarOpen, setSidebarOpen] = useState(false);

  const [themeMode, setThemeMode] = useState<'dark' | 'light'>(() => {
    const saved = window.localStorage.getItem(THEME_KEY);
    return saved === 'light' ? 'light' : 'dark';
  });

  const [rangePreset, setRangePreset] = useState<OverviewRangePreset>('30d');
  const [overview, setOverview] = useState<AdminOverviewExtended | null>(null);
  const [recentUsers, setRecentUsers] = useState<AdminUserSummaryExtended[]>([]);
  const [loadingOverview, setLoadingOverview] = useState(false);
  const [overviewError, setOverviewError] = useState('');
  const [soundPrefs, setSoundPrefs] = useState<AdminSoundPreferences>(() =>
    loadLocalSoundPreferences(),
  );

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', themeMode);
    window.localStorage.setItem(THEME_KEY, themeMode);
  }, [themeMode]);

  useEffect(() => {
    const unsubscribe = subscribeAdminSession((next) => setSession(next));
    const saved = loadSavedAdminSession();
    if (saved?.refreshToken && saved.expiresAtMs - 300_000 <= Date.now()) {
      void refreshAdminSession();
    }
    return unsubscribe;
  }, []);

  const handleAuthExpired = useCallback(() => {
    saveAdminSession(null);
    setSession(null);
    setOverview(null);
    setUnauthView('login');
  }, []);

  const loadOverviewAndUsers = useCallback(async () => {
    if (!session) return;
    setLoadingOverview(true);
    setOverviewError('');
    try {
      const bounds = presetToBounds(rangePreset);
      const [ov, usersRes] = await Promise.all([
        fetchAdminOverview(session.accessToken, bounds),
        fetchAdminUsers(session.accessToken, { sortBy: 'lastActive', sortDir: 'desc', limit: 8 }),
      ]);
      setOverview(ov);
      setRecentUsers(usersRes.users);
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        handleAuthExpired();
        return;
      }
      setOverviewError(err instanceof Error ? err.message : 'Unable to reach telemetry server.');
    } finally {
      setLoadingOverview(false);
    }
  }, [session, rangePreset, handleAuthExpired]);

  useEffect(() => {
    if (!session) return;
    void loadOverviewAndUsers();
    void fetchAdminPreferences(session.accessToken)
      .then((prefs) => setSoundPrefs(prefs))
      .catch(() => {});
  }, [session, loadOverviewAndUsers]);

  const handleLogin = (newSession: AdminSession) => {
    saveAdminSession(newSession);
    setSession(newSession);
    setRoute({ name: 'dashboard' });
  };

  const handleLogout = async () => {
    await adminLogout(session?.refreshToken);
    setSession(null);
    setOverview(null);
    setUnauthView('landing');
    setRoute({ name: 'dashboard' });
  };

  if (!session) {
    if (unauthView === 'login') {
      return (
        <LoginView
          onSuccess={handleLogin}
          onBackToLanding={() => setUnauthView('landing')}
        />
      );
    }
    return <LandingView onGoToLogin={() => setUnauthView('login')} />;
  }

  const navigate = (next: Route) => {
    setRoute(next);
    setSidebarOpen(false);
  };

  const adminName = session.admin.email.split('@')[0] || 'Admin';

  return (
    <div className="cosmic-shell">
      <div className="mobile-topbar">
        <div className="brand-lockup" style={{ color: 'var(--text-primary)' }}>
          <div className="brand-pulse-icon" aria-hidden="true">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4">
              <path d="M3 12h4l3-7 4 14 3-7h4" />
            </svg>
          </div>
          <span>IronLog</span>
        </div>
        <button
          type="button"
          className="nav-pill"
          onClick={() => setSidebarOpen((o) => !o)}
        >
          {sidebarOpen ? 'Close' : 'Menu'}
        </button>
      </div>

      <div className="workspace-shell">
        <aside className={`sidebar ${sidebarOpen ? 'open' : ''}`}>
          <div>
            <div className="brand-lockup" style={{ color: 'var(--text-primary)' }}>
              <div className="brand-pulse-icon" aria-hidden="true">
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4">
                  <path d="M3 12h4l3-7 4 14 3-7h4" />
                </svg>
              </div>
              <span>IronLog</span>
            </div>

            <nav className="sidebar-nav" aria-label="Main navigation">
              <button
                type="button"
                className={`sidebar-item ${route.name === 'dashboard' ? 'active' : ''}`}
                onClick={() => navigate({ name: 'dashboard' })}
              >
                Dashboard
              </button>
              <button
                type="button"
                className={`sidebar-item ${
                  route.name === 'users' || route.name === 'user-detail' ? 'active' : ''
                }`}
                onClick={() => navigate({ name: 'users' })}
              >
                Users
              </button>
              <button
                type="button"
                className={`sidebar-item ${route.name === 'analytics' ? 'active' : ''}`}
                onClick={() => navigate({ name: 'analytics' })}
              >
                Analytics
              </button>
              <button
                type="button"
                className={`sidebar-item ${route.name === 'achievements' ? 'active' : ''}`}
                onClick={() => navigate({ name: 'achievements' })}
              >
                Achievements
              </button>
              <button
                type="button"
                className={`sidebar-item ${route.name === 'settings' ? 'active' : ''}`}
                onClick={() => navigate({ name: 'settings' })}
              >
                Settings
              </button>
            </nav>
          </div>

          <button
            type="button"
            className="sidebar-item sidebar-logout"
            onClick={() => void handleLogout()}
          >
            Logout
          </button>
        </aside>

        <main className="workspace-main">
          {overviewError && (
            <div
              className="glass-card"
              style={{
                marginBottom: 16,
                borderColor: 'rgba(239, 68, 68, 0.45)',
                color: '#fca5a5',
              }}
            >
              {overviewError}
            </div>
          )}

          {(route.name === 'dashboard' || route.name === 'analytics' || route.name === 'achievements') &&
            (loadingOverview && !overview ? (
              <div className="glass-card" style={{ padding: 48, textAlign: 'center' }}>
                Synchronizing IronLog analytics from backend...
              </div>
            ) : overview ? (
              <OverviewPage
                adminName={adminName}
                overview={overview}
                recentUsers={recentUsers}
                rangePreset={rangePreset}
                onChangeRangePreset={(p) => setRangePreset(p)}
                sectionMode={route.name}
                onSelectUser={(userId) => navigate({ name: 'user-detail', userId })}
                onViewAllUsers={() => navigate({ name: 'users' })}
              />
            ) : null)}

          {route.name === 'users' && (
            <UsersPage
              token={session.accessToken}
              onSelectUser={(userId) => navigate({ name: 'user-detail', userId })}
              onAuthExpired={handleAuthExpired}
            />
          )}

          {route.name === 'user-detail' && (
            <UserDetailPage
              token={session.accessToken}
              userId={route.userId}
              themeMode={themeMode}
              onBack={() => navigate({ name: 'users' })}
              onAuthExpired={handleAuthExpired}
            />
          )}

          {route.name === 'settings' && (
            <SettingsPage
              session={session}
              themeMode={themeMode}
              onToggleTheme={(next) => setThemeMode(next)}
              soundPrefs={soundPrefs}
              onChangeSoundPrefs={setSoundPrefs}
              onLogout={handleLogout}
              onAuthExpired={handleAuthExpired}
            />
          )}
        </main>
      </div>
    </div>
  );
}
