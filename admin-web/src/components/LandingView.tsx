import React from 'react';

export function LandingView({ onGoToLogin }: { onGoToLogin: () => void }) {
  return (
    <div className="landing-root">
      <div className="landing-backdrop" />
      <div className="landing-scrim" />
      <div className="landing-particles" />

      <header className="landing-nav">
        <div className="brand-lockup">
          <div className="brand-pulse-icon" aria-hidden="true">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round">
              <path d="M3 12h4l3-7 4 14 3-7h4" />
            </svg>
          </div>
          <span>IronLog</span>
        </div>
      </header>

      <main className="landing-content">
        <div className="landing-hero-copy">
          <h1 className="landing-h1">
            STRONGER <br />
            THAN <span className="landing-h1-accent">YESTERDAY.</span>
          </h1>
          <p className="landing-sub">
            Track your workouts. Understand your body. Transform your performance.
          </p>

          <button
            type="button"
            className="btn-neon-pill"
            onClick={onGoToLogin}
          >
            <span>Login</span>
            <span aria-hidden="true">-&gt;</span>
          </button>

          <div className="landing-pillars">
            <div className="landing-pillar">
              <div className="landing-pillar-icon" aria-hidden="true">
                <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                  <path d="M6 7v10M18 7v10M3 9v6M21 9v6M6 12h12" />
                </svg>
              </div>
              <span>
                Track
                <br />
                Workouts
              </span>
            </div>

            <div className="landing-pillar">
              <div className="landing-pillar-icon" aria-hidden="true">
                <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                  <path d="M4 19h16M7 15l3-4 4 3 4-7" />
                </svg>
              </div>
              <span>
                Analyze
                <br />
                Progress
              </span>
            </div>

            <div className="landing-pillar">
              <div className="landing-pillar-icon" aria-hidden="true">
                <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                  <path d="M8 21h8M12 17v4M7 4h10v4a5 5 0 0 1-10 0V4zM5 4H3v2a3 3 0 0 0 3 3M19 4h2v2a3 3 0 0 1-3 3" />
                </svg>
              </div>
              <span>
                Reach
                <br />
                New PRs
              </span>
            </div>
          </div>
        </div>
      </main>

      <footer className="landing-scroll-cue">
        <button
          type="button"
          className="link-btn"
          style={{ color: '#94a3b8' }}
          onClick={onGoToLogin}
        >
          Proceed to Portal
        </button>
      </footer>
    </div>
  );
}
