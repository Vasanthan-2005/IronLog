import React, { useCallback, useEffect, useState } from 'react';
import { AnimatePresence, motion, MotionConfig } from 'framer-motion';
import {
  Activity,
  BarChart3,
  Box,
  ChevronLeft,
  ChevronRight,
  FileBarChart2,
  LayoutDashboard,
  LogOut,
  Menu,
  Settings,
  Trophy,
  Users,
  X,
} from 'lucide-react';
import {
  adminLogout,
  AdminAuthRevokedError,
  AdminOverviewExtended,
  AdminSession,
  AdminSoundPreferences,
  AdminUserSummaryExtended,
  fetchAdminOverview,
  fetchAdminPreferences,
  fetchAdminUserDetail,
  fetchAdminUsers,
  loadLocalSoundPreferences,
  loadSavedAdminSession,
  refreshAdminSession,
  saveAdminSession,
  subscribeAdminSession,
} from './api';
import { getSwrCache, invalidateSwrCache, makeCacheKey, setSwrCache } from './swrCache';
import { LandingView } from './components/LandingView';
import { LoginView } from './components/LoginView';
import { OverviewPage, OverviewRangePreset } from './components/OverviewPage';
import { UsersPage } from './components/UsersPage';
import { ReportsPage } from './components/ReportsPage';
import { UserDetailPage } from './components/UserDetailPage';
import { SettingsPage } from './components/SettingsPage';

type Route =
  | { name: 'dashboard' }
  | { name: 'users' }
  | { name: 'analytics' }
  | { name: 'reports' }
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
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);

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
  const [anatomyModalTrigger, setAnatomyModalTrigger] = useState(0);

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
    const ovKey = makeCacheKey('overview', rangePreset);
    const recentKey = makeCacheKey('users-recent', rangePreset);
    const cachedOv = getSwrCache<AdminOverviewExtended>(ovKey);
    const cachedRecent = getSwrCache<AdminUserSummaryExtended[]>(recentKey);
    if (cachedOv) setOverview(cachedOv);
    if (cachedRecent) setRecentUsers(cachedRecent);
    setLoadingOverview(!cachedOv);
    setOverviewError('');
    try {
      const bounds = presetToBounds(rangePreset);
      const [ov, usersRes] = await Promise.all([
        fetchAdminOverview(session.accessToken, bounds),
        fetchAdminUsers(session.accessToken, { sortBy: 'lastActive', sortDir: 'desc', limit: 8 }),
      ]);
      setOverview(ov);
      setRecentUsers(usersRes.users);
      setSwrCache(ovKey, ov);
      setSwrCache(recentKey, usersRes.users);

      // Warm overview date presets, default Users table & top 3 athlete profiles (3m preset) silently for 0ms navigation
      for (const altPreset of ['all', '7d', '30d', '90d'] as const) {
        if (altPreset === rangePreset) continue;
        const altKey = makeCacheKey('overview', altPreset);
        if (!getSwrCache(altKey)) {
          void fetchAdminOverview(session.accessToken, presetToBounds(altPreset))
            .then((altOv) => setSwrCache(altKey, altOv))
            .catch(() => {});
        }
      }

      const defaultUsersKey = makeCacheKey('users', '', 'all', 'registered', 'desc', 'all', 1);
      if (!getSwrCache(defaultUsersKey)) {
        void fetchAdminUsers(session.accessToken, {
          q: '',
          status: 'all',
          sortBy: 'registered',
          sortDir: 'desc',
          fromMs: null,
          page: 1,
          limit: 12,
        })
          .then((res) => setSwrCache(defaultUsersKey, res))
          .catch(() => {});
      }

      const nowMs = Date.now();
      const threeMonthsAgoMs = nowMs - 90 * 86400 * 1000;
      for (const u of usersRes.users.slice(0, 3)) {
        const detailKey = makeCacheKey('user-detail', u.userId, '3m', '', '', 1, 1);
        if (!getSwrCache(detailKey)) {
          void fetchAdminUserDetail(session.accessToken, u.userId, {
            fromMs: threeMonthsAgoMs,
            toMs: nowMs,
            limit: 12,
            weekStartDay: 7,
          })
            .then((d) => {
              setSwrCache(detailKey, d);
              setSwrCache(makeCacheKey('user-detail-modal', u.userId, '3m'), d);
            })
            .catch(() => {});
        }
      }
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        handleAuthExpired();
        return;
      }
      if (!cachedOv) {
        setOverviewError(err instanceof Error ? err.message : 'Unable to reach telemetry server.');
      }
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
    invalidateSwrCache();
    setSession(null);
    setOverview(null);
    setRecentUsers([]);
    setUnauthView('landing');
    setRoute({ name: 'dashboard' });
  };

  const navigate = (next: Route, { openAnatomyModal = false } = {}) => {
    setRoute(next);
    setSidebarOpen(false);
    if (openAnatomyModal) {
      setAnatomyModalTrigger((c) => c + 1);
    } else {
      setAnatomyModalTrigger(0);
    }
  };

  if (!session) {
    return (
      <MotionConfig reducedMotion="user">
        <AnimatePresence mode="wait">
          {unauthView === 'login' ? (
            <motion.div
              key="login-route"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.25 }}
            >
              <LoginView
                onSuccess={handleLogin}
                onBackToLanding={() => setUnauthView('landing')}
              />
            </motion.div>
          ) : (
            <motion.div
              key="landing-route"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.25 }}
            >
              <LandingView onGoToLogin={() => setUnauthView('login')} />
            </motion.div>
          )}
        </AnimatePresence>
      </MotionConfig>
    );
  }

  const adminName = session.admin.email.split('@')[0] || 'Admin';

  const navItems = [
    { id: 'dashboard', label: 'Dashboard', icon: LayoutDashboard, active: route.name === 'dashboard', onClick: () => navigate({ name: 'dashboard' }) },
    { id: 'users', label: 'Users', icon: Users, active: route.name === 'users' || route.name === 'user-detail', onClick: () => navigate({ name: 'users' }) },
    { id: 'analytics', label: 'Analytics', icon: BarChart3, active: route.name === 'analytics', onClick: () => navigate({ name: 'analytics' }) },
    { id: 'reports', label: 'Reports', icon: FileBarChart2, active: route.name === 'reports', onClick: () => navigate({ name: 'reports' }) },
    { id: 'achievements', label: 'Achievements', icon: Trophy, active: route.name === 'achievements', onClick: () => navigate({ name: 'achievements' }) },
    {
      id: 'anatomy',
      label: '3D Anatomy',
      icon: Box,
      active: false,
      onClick: () => {
        const targetUserId = route.name === 'user-detail' ? route.userId : recentUsers[0]?.userId;
        if (targetUserId) {
          navigate({ name: 'user-detail', userId: targetUserId }, { openAnatomyModal: true });
        } else {
          navigate({ name: 'users' });
        }
      },
    },
    { id: 'settings', label: 'Settings', icon: Settings, active: route.name === 'settings', onClick: () => navigate({ name: 'settings' }) },
  ];

  return (
    <MotionConfig reducedMotion="user">
      <div className="cosmic-shell">
        <div className="mobile-topbar">
          <div className="brand-lockup" style={{ color: 'var(--text-primary)' }}>
            <div className="brand-pulse-icon" aria-hidden="true">
              <Activity size={16} strokeWidth={2.5} />
            </div>
            <span>IronLog</span>
          </div>
          <button
            type="button"
            className="nav-pill"
            aria-label={sidebarOpen ? 'Close navigation menu' : 'Open navigation menu'}
            onClick={() => setSidebarOpen((o) => !o)}
          >
            {sidebarOpen ? <X size={16} /> : <Menu size={16} />}
          </button>
        </div>

        <div className={`workspace-shell ${sidebarCollapsed ? 'collapsed' : ''}`}>
          <aside className={`sidebar ${sidebarOpen ? 'open' : ''} ${sidebarCollapsed ? 'collapsed' : ''}`}>
            <div>
              <div className="sidebar-brand-row">
                <div className="brand-lockup" style={{ color: 'var(--text-primary)' }}>
                  <div className="brand-pulse-icon" aria-hidden="true">
                    <Activity size={18} strokeWidth={2.5} />
                  </div>
                  {!sidebarCollapsed && <span>IronLog</span>}
                </div>
                <button
                  type="button"
                  className="sidebar-collapse-btn"
                  aria-label={sidebarCollapsed ? 'Expand sidebar' : 'Collapse sidebar'}
                  title={sidebarCollapsed ? 'Expand sidebar' : 'Collapse sidebar'}
                  onClick={() => setSidebarCollapsed((c) => !c)}
                >
                  {sidebarCollapsed ? <ChevronRight size={15} /> : <ChevronLeft size={15} />}
                </button>
              </div>

              <nav className="sidebar-nav" aria-label="Main navigation">
                {navItems.map((item) => {
                  const Icon = item.icon;
                  return (
                    <button
                      key={item.id}
                      type="button"
                      title={sidebarCollapsed ? item.label : undefined}
                      className={`sidebar-item ${item.active ? 'active' : ''}`}
                      onClick={item.onClick}
                    >
                      <Icon size={18} style={{ flexShrink: 0 }} />
                      {!sidebarCollapsed && <span>{item.label}</span>}
                    </button>
                  );
                })}
              </nav>
            </div>

            <button
              type="button"
              title={sidebarCollapsed ? 'Logout' : undefined}
              className="sidebar-item sidebar-logout"
              onClick={() => void handleLogout()}
            >
              <LogOut size={18} style={{ flexShrink: 0 }} />
              {!sidebarCollapsed && <span>Logout</span>}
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

            <motion.div
              key={route.name === 'user-detail' ? `user-${route.userId}` : route.name}
              initial={{ opacity: 0.92, y: 4 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.08 }}
            >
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

                {route.name === 'reports' &&
                  (overview ? (
                    <ReportsPage data={overview} />
                  ) : (
                    <div className="glass-card" style={{ padding: 48, textAlign: 'center' }}>
                      Loading platform reports...
                    </div>
                  ))}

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
                    anatomyModalTrigger={anatomyModalTrigger}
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
              </motion.div>
          </main>
        </div>
      </div>
    </MotionConfig>
  );
}
