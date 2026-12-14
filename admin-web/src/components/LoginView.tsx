import React, { useState } from 'react';
import { adminLogin, AdminSession } from '../api';

export function LoginView({
  onSuccess,
  onBackToLanding,
}: {
  onSuccess: (session: AdminSession) => void;
  onBackToLanding?: () => void;
}) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [statusHint, setStatusHint] = useState('');

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!email.trim() || !password) {
      setError('Please enter your administrator email and password.');
      return;
    }
    setBusy(true);
    setError('');
    setStatusHint('');
    try {
      const session = await adminLogin(email.trim(), password, (msg) => {
        setStatusHint(msg);
      });
      onSuccess(session);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Login failed.');
    } finally {
      setBusy(false);
      setStatusHint('');
    }
  };

  return (
    <div className="login-root">
      <div className="login-form-panel">
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
          <div className="brand-lockup">
            <div className="brand-pulse-icon" aria-hidden="true">
              <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round">
                <path d="M3 12h4l3-7 4 14 3-7h4" />
              </svg>
            </div>
            <span>IronLog</span>
          </div>
          {onBackToLanding && (
            <button type="button" className="link-btn" onClick={onBackToLanding}>
              &lt;- Home
            </button>
          )}
        </div>

        <h1 className="login-heading">
          Your Fitness Journey
          <br />
          Starts Here
        </h1>

        <form onSubmit={handleSubmit} style={{ display: 'grid', gap: 14 }}>
          <div className="icon-input-wrap">
            <span className="icon-input-prefix" aria-hidden="true">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                <path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2" />
                <circle cx="12" cy="7" r="4" />
              </svg>
            </span>
            <input
              type="email"
              className="input-cosmic"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="Email Address"
              required
              autoComplete="email"
            />
          </div>

          <div className="icon-input-wrap">
            <span className="icon-input-prefix" aria-hidden="true">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                <rect x="3" y="11" width="18" height="11" rx="2" />
                <path d="M7 11V7a5 5 0 0 1 10 0v4" />
              </svg>
            </span>
            <input
              type={showPassword ? 'text' : 'password'}
              className="input-cosmic"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="Password"
              required
              autoComplete="current-password"
            />
            <button
              type="button"
              className="icon-input-suffix"
              aria-label={showPassword ? 'Hide password' : 'Show password'}
              onClick={() => setShowPassword((v) => !v)}
            >
              {showPassword ? (
                <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                  <path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19" />
                  <line x1="1" y1="1" x2="23" y2="23" />
                </svg>
              ) : (
                <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                  <path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z" />
                  <circle cx="12" cy="12" r="3" />
                </svg>
              )}
            </button>
          </div>

          {statusHint && (
            <div
              style={{
                padding: '10px 12px',
                borderRadius: 11,
                fontSize: 12,
                background: 'rgba(56, 189, 248, 0.12)',
                border: '1px solid rgba(56, 189, 248, 0.35)',
                color: '#7dd3fc',
              }}
            >
              {statusHint}
            </div>
          )}

          {error && (
            <div
              style={{
                padding: '10px 12px',
                borderRadius: 11,
                fontSize: 12,
                background: 'rgba(239, 68, 68, 0.14)',
                border: '1px solid rgba(239, 68, 68, 0.38)',
                color: '#fca5a5',
              }}
            >
              {error}
            </div>
          )}

          <button
            type="submit"
            disabled={busy}
            className="btn-neon-pill"
            style={{ width: '100%', marginTop: 6 }}
          >
            <span>{busy ? 'Authenticating...' : 'Login'}</span>
            {!busy && <span aria-hidden="true">-&gt;</span>}
          </button>
        </form>
      </div>

      <div className="login-visual-stage" aria-hidden="true">
        <div className="login-orbit-ring" />
        <img
          src="/images/login-hologram.jpg"
          alt="Holographic 3D muscular anatomy visualization"
          className="login-hologram-img"
        />
      </div>
    </div>
  );
}
