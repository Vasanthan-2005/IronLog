import { useState } from 'react';
import {
  AdminSession,
  loadSavedAdminSession,
  saveAdminSession,
} from './api';
import { IntelligenceOrbCanvas, SceneMode } from './components/IntelligenceOrbCanvas';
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
  const [route, setRoute] = useState<RouteView>({ tab: 'overview' });

  function handleLoginSuccess(nextSession: AdminSession) {
    saveAdminSession(nextSession);
    setSession(nextSession);
    setRoute({ tab: 'overview' });
  }

  function handleLogout() {
    saveAdminSession(null);
    setSession(null);
  }

  const sceneMode: SceneMode = !session ? 'login' : route.tab;

  return (
    <>
      <IntelligenceOrbCanvas sceneMode={sceneMode} />
      <div className="shell">
        {!session ? (
          <LoginView onSuccess={handleLoginSuccess} />
        ) : (
          <>
            <header className="topbar">
              <div className="brand">
                <div className="brand-mark">IL</div>
                <div>
                  <div style={{ fontWeight: 900, fontSize: 15, letterSpacing: '0.07em' }}>
                    IRONLOG MATRIX
                  </div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginTop: 2 }}>
                    <span className="pulse-dot" />
                    <span style={{ fontSize: 11.5, color: 'var(--text-secondary)' }}>
                      {session.admin.email} · ADMIN NODE
                    </span>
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

            <main key={route.tab} className="main-content holo-stage">
              {route.tab === 'overview' && (
                <OverviewPage
                  token={session.accessToken}
                  onSelectUser={(userId) =>
                    setRoute({ tab: 'userDetail', userId })
                  }
                  onNavigateUsers={() => setRoute({ tab: 'users' })}
                />
              )}
              {route.tab === 'users' && (
                <UsersPage
                  token={session.accessToken}
                  onSelectUser={(userId) =>
                    setRoute({ tab: 'userDetail', userId })
                  }
                />
              )}
              {route.tab === 'userDetail' && (
                <UserDetailPage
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
