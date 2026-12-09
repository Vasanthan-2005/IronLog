import { useState } from 'react';
import {
  AdminSession,
  getSavedApiBase,
  loadSavedAdminSession,
  saveAdminSession,
} from './api';
import { IntelligenceOrbCanvas } from './components/IntelligenceOrbCanvas';
import { LoginView } from './components/LoginView';
import { OverviewPage } from './components/OverviewPage';
import { UsersPage } from './components/UsersPage';
import { UserDetailPage } from './components/UserDetailPage';

type RouteView =
  | { tab: 'overview' }
  | { tab: 'users' }
  | { tab: 'userDetail'; userId: string };

export function App() {
  const [session, setSession] = useState<AdminSession | null>(() =>
    loadSavedAdminSession(),
  );
  const [apiBase, setApiBase] = useState<string>(() => getSavedApiBase());
  const [route, setRoute] = useState<RouteView>({ tab: 'overview' });

  function handleLoginSuccess(nextSession: AdminSession, nextBase: string) {
    saveAdminSession(nextSession);
    setSession(nextSession);
    setApiBase(nextBase);
    setRoute({ tab: 'overview' });
  }

  function handleLogout() {
    saveAdminSession(null);
    setSession(null);
  }

  return (
    <>
      <IntelligenceOrbCanvas />
      <div className="shell">
        {!session ? (
          <LoginView onSuccess={handleLoginSuccess} />
        ) : (
          <>
            <header className="topbar">
              <div className="brand">
                <div className="brand-mark">IL</div>
                <div>
                  <div style={{ fontWeight: 800, fontSize: 15 }}>IRONLOG MATRIX</div>
                  <div style={{ fontSize: 11.5, color: 'var(--text-secondary)' }}>
                    {session.admin.email} · {apiBase}
                  </div>
                </div>
              </div>

              <nav className="nav-pills">
                <button
                  className={`nav-pill ${route.tab === 'overview' ? 'active' : ''}`}
                  onClick={() => setRoute({ tab: 'overview' })}
                >
                  Overview
                </button>
                <button
                  className={`nav-pill ${
                    route.tab === 'users' || route.tab === 'userDetail'
                      ? 'active'
                      : ''
                  }`}
                  onClick={() => setRoute({ tab: 'users' })}
                >
                  Users
                </button>
              </nav>

              <button className="btn btn-secondary" onClick={handleLogout}>
                Sign Out
              </button>
            </header>

            <main className="main-content">
              {route.tab === 'overview' && (
                <OverviewPage
                  apiBase={apiBase}
                  token={session.accessToken}
                  onSelectUser={(userId) =>
                    setRoute({ tab: 'userDetail', userId })
                  }
                  onNavigateUsers={() => setRoute({ tab: 'users' })}
                />
              )}
              {route.tab === 'users' && (
                <UsersPage
                  apiBase={apiBase}
                  token={session.accessToken}
                  onSelectUser={(userId) =>
                    setRoute({ tab: 'userDetail', userId })
                  }
                />
              )}
              {route.tab === 'userDetail' && (
                <UserDetailPage
                  apiBase={apiBase}
                  token={session.accessToken}
                  userId={route.userId}
                  onBack={() => setRoute({ tab: 'users' })}
                />
              )}
            </main>
          </>
        )}
      </div>
    </>
  );
}
