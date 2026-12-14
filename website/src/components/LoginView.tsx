import React, { lazy, Suspense, useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  Activity,
  AlertCircle,
  ArrowLeft,
  ArrowRight,
  CheckCircle2,
  Eye,
  EyeOff,
  KeyRound,
  Loader2,
  Lock,
  Mail,
  ShieldCheck,
} from 'lucide-react';
import {
  adminLogin,
  AdminSession,
  BackendWakeStatus,
  completeAdminPasswordReset,
  getBackendWakeStatus,
  subscribeBackendWakeStatus,
  verifyAdminForPasswordReset,
  wakeBackend,
} from '../api';

const LazyHeroHologram3DCanvas = lazy(() =>
  import('./HeroHologram3DCanvas').then((m) => ({ default: m.HeroHologram3DCanvas })),
);

const REMEMBER_EMAIL_KEY = 'ironlog_remembered_admin_email';

function isValidEmail(val: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(val.trim());
}

export function LoginView({
  onSuccess,
  onBackToLanding,
}: {
  onSuccess: (session: AdminSession) => void;
  onBackToLanding?: () => void;
}) {
  const [authScreen, setAuthScreen] = useState<'login' | 'forgot'>('login');

  // Login form state
  const [email, setEmail] = useState(() => {
    try {
      return window.localStorage.getItem(REMEMBER_EMAIL_KEY) || '';
    } catch {
      return '';
    }
  });
  const [password, setPassword] = useState('');
  const [rememberMe, setRememberMe] = useState(() => {
    try {
      return Boolean(window.localStorage.getItem(REMEMBER_EMAIL_KEY));
    } catch {
      return true;
    }
  });
  const [showPassword, setShowPassword] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [fieldErrors, setFieldErrors] = useState<{ email?: string; password?: string }>({});
  const [statusHint, setStatusHint] = useState('');
  const [wakeStatus, setWakeStatus] = useState<BackendWakeStatus>(() => getBackendWakeStatus());

  useEffect(() => {
    void wakeBackend();
    return subscribeBackendWakeStatus(setWakeStatus);
  }, []);

  // Forgot-password 2-step state (Step 1: Admin Verification -> Step 2: Athlete Password Reset)
  const [forgotStep, setForgotStep] = useState<1 | 2>(1);
  const [adminEmail, setAdminEmail] = useState('');
  const [adminPassword, setAdminPassword] = useState('');
  const [showAdminPwd, setShowAdminPwd] = useState(false);
  const [verificationToken, setVerificationToken] = useState('');
  const [targetUserEmail, setTargetUserEmail] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showNewPwd, setShowNewPwd] = useState(false);
  const [forgotBusy, setForgotBusy] = useState(false);
  const [forgotError, setForgotError] = useState('');
  const [forgotSuccess, setForgotSuccess] = useState('');

  useEffect(() => {
    setError('');
    setFieldErrors({});
  }, [authScreen]);

  const handleLoginSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const errs: { email?: string; password?: string } = {};
    if (!email.trim()) {
      errs.email = 'Email address is required.';
    } else if (!isValidEmail(email)) {
      errs.email = 'Enter a valid email address.';
    }
    if (!password) {
      errs.password = 'Password is required.';
    }

    if (errs.email || errs.password) {
      setFieldErrors(errs);
      return;
    }

    setFieldErrors({});
    setBusy(true);
    setError('');
    setStatusHint('');

    try {
      if (rememberMe) {
        window.localStorage.setItem(REMEMBER_EMAIL_KEY, email.trim());
      } else {
        window.localStorage.removeItem(REMEMBER_EMAIL_KEY);
      }
      const session = await adminLogin(email.trim(), password, (msg) => {
        setStatusHint(msg);
      });
      onSuccess(session);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in. Verify your credentials.');
    } finally {
      setBusy(false);
      setStatusHint('');
    }
  };

  const handleVerifyAdminStep = async (e: React.FormEvent) => {
    e.preventDefault();
    setForgotError('');
    setForgotSuccess('');
    if (!adminEmail.trim() || !isValidEmail(adminEmail)) {
      setForgotError('Enter a valid administrator email address.');
      return;
    }
    if (!adminPassword) {
      setForgotError('Administrator password is required.');
      return;
    }

    setForgotBusy(true);
    try {
      const res = await verifyAdminForPasswordReset(adminEmail.trim(), adminPassword);
      setVerificationToken(res.verificationToken);
      setForgotStep(2);
    } catch (err) {
      setForgotError(err instanceof Error ? err.message : 'Administrator verification failed.');
    } finally {
      setForgotBusy(false);
    }
  };

  const handleCompleteResetStep = async (e: React.FormEvent) => {
    e.preventDefault();
    setForgotError('');
    setForgotSuccess('');
    if (!targetUserEmail.trim()) {
      setForgotError('Enter the athlete email or user ID to reset.');
      return;
    }
    if (newPassword.length < 8 || !/[a-zA-Z]/.test(newPassword) || !/\d/.test(newPassword)) {
      setForgotError('New password must be at least 8 characters and include letters and numbers.');
      return;
    }
    if (newPassword !== confirmPassword) {
      setForgotError('Passwords do not match.');
      return;
    }

    setForgotBusy(true);
    try {
      const res = await completeAdminPasswordReset({
        verificationToken,
        userIdentifier: targetUserEmail.trim(),
        newPassword,
        confirmPassword,
      });
      setForgotSuccess(res.message || 'Password updated cleanly.');
      window.setTimeout(() => {
        setAuthScreen('login');
        setForgotStep(1);
        setAdminPassword('');
        setNewPassword('');
        setConfirmPassword('');
        setVerificationToken('');
        setForgotSuccess('');
      }, 1600);
    } catch (err) {
      setForgotError(err instanceof Error ? err.message : 'Failed to reset password.');
    } finally {
      setForgotBusy(false);
    }
  };

  return (
    <div className="login-page-shell">
      <div className="login-ambient-glow" aria-hidden="true" />
      <div className="landing-particles" aria-hidden="true" />

      <div className="login-grid-container">
        {/* Left Auth Card */}
        <motion.div
          initial={{ opacity: 0, y: 18 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.4, ease: 'easeOut' }}
          className="login-card-surface"
        >
          <div className="login-card-top">
            <div className="brand-lockup">
              <div className="brand-pulse-icon" aria-hidden="true">
                <Activity size={18} strokeWidth={2.5} />
              </div>
              <div>
                <span>IronLog</span>
                <div className="brand-micro-tag">FITNESS OS</div>
              </div>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              {wakeStatus === 'waking' && (
                <span className="status-badge inactive" style={{ fontSize: 10 }}>
                  Waking Server...
                </span>
              )}
              {wakeStatus === 'ready' && (
                <span className="status-badge active" style={{ fontSize: 10 }}>
                  Cloud Ready
                </span>
              )}
              {onBackToLanding && (
                <button
                  type="button"
                  className="ghost-nav-link"
                  onClick={onBackToLanding}
                >
                  <ArrowLeft size={14} />
                  <span>Home</span>
                </button>
              )}
            </div>
          </div>

          <AnimatePresence mode="wait">
            {authScreen === 'login' ? (
              <motion.div
                key="login-panel"
                initial={{ opacity: 0, x: -12 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: 12 }}
                transition={{ duration: 0.22 }}
              >
                <h1 className="login-headline">
                  Your Fitness Journey
                  <span className="landing-h1-accent"> Starts Here.</span>
                </h1>
                <p className="login-subtitle">
                  Sign in to access live 3D anatomy telemetry, progressive workouts, and macro analytics.
                </p>

                <form noValidate onSubmit={handleLoginSubmit} className="login-form-stack">
                  <div>
                    <label htmlFor="login-email" className="field-label">
                      Email Address
                    </label>
                    <div className={`icon-input-wrap ${fieldErrors.email ? 'has-error' : ''}`}>
                      <span className="icon-input-prefix" aria-hidden="true">
                        <Mail size={16} />
                      </span>
                      <input
                        id="login-email"
                        type="email"
                        className="input-cosmic"
                        value={email}
                        onChange={(e) => {
                          setEmail(e.target.value);
                          if (fieldErrors.email) setFieldErrors((p) => ({ ...p, email: undefined }));
                        }}
                        placeholder="athlete@ironlog.fit"
                        autoComplete="email"
                        aria-invalid={Boolean(fieldErrors.email)}
                      />
                    </div>
                    {fieldErrors.email && (
                      <div className="field-error-text" role="alert">
                        <AlertCircle size={13} />
                        <span>{fieldErrors.email}</span>
                      </div>
                    )}
                  </div>

                  <div>
                    <label htmlFor="login-password" className="field-label">
                      Password
                    </label>
                    <div className={`icon-input-wrap ${fieldErrors.password ? 'has-error' : ''}`}>
                      <span className="icon-input-prefix" aria-hidden="true">
                        <Lock size={16} />
                      </span>
                      <input
                        id="login-password"
                        type={showPassword ? 'text' : 'password'}
                        className="input-cosmic"
                        value={password}
                        onChange={(e) => {
                          setPassword(e.target.value);
                          if (fieldErrors.password) setFieldErrors((p) => ({ ...p, password: undefined }));
                        }}
                        placeholder="Enter your password"
                        autoComplete="current-password"
                        aria-invalid={Boolean(fieldErrors.password)}
                      />
                      <button
                        type="button"
                        className="icon-input-suffix"
                        aria-label={showPassword ? 'Hide password' : 'Show password'}
                        onClick={() => setShowPassword((v) => !v)}
                      >
                        {showPassword ? <EyeOff size={17} /> : <Eye size={17} />}
                      </button>
                    </div>
                    {fieldErrors.password && (
                      <div className="field-error-text" role="alert">
                        <AlertCircle size={13} />
                        <span>{fieldErrors.password}</span>
                      </div>
                    )}
                  </div>

                  <div className="login-aux-row">
                    <label className="remember-check">
                      <input
                        type="checkbox"
                        checked={rememberMe}
                        onChange={(e) => setRememberMe(e.target.checked)}
                      />
                      <span>Remember me</span>
                    </label>

                    <button
                      type="button"
                      className="link-btn"
                      onClick={() => {
                        setForgotStep(1);
                        setForgotError('');
                        setAuthScreen('forgot');
                      }}
                    >
                      Forgot password?
                    </button>
                  </div>

                  {statusHint && (
                    <div className="auth-banner-info" role="status">
                      <Loader2 size={15} className="spin-icon" />
                      <span>{statusHint}</span>
                    </div>
                  )}

                  {error && (
                    <div className="auth-banner-error" role="alert">
                      <AlertCircle size={15} />
                      <span>{error}</span>
                    </div>
                  )}

                  <motion.button
                    type="submit"
                    disabled={busy}
                    whileHover={busy ? undefined : { scale: 1.015 }}
                    whileTap={busy ? undefined : { scale: 0.985 }}
                    className="btn-neon-pill"
                    style={{ width: '100%', marginTop: 4 }}
                  >
                    {busy ? (
                      <>
                        <Loader2 size={17} className="spin-icon" />
                        <span>Signing In...</span>
                      </>
                    ) : (
                      <>
                        <span>Login</span>
                        <ArrowRight size={17} />
                      </>
                    )}
                  </motion.button>
                </form>
              </motion.div>
            ) : (
              <motion.div
                key="forgot-panel"
                initial={{ opacity: 0, x: 12 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -12 }}
                transition={{ duration: 0.22 }}
              >
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: 8 }}>
                  <span className="status-badge active" style={{ fontSize: 11 }}>
                    <ShieldCheck size={13} /> Step {forgotStep} of 2
                  </span>
                  <button
                    type="button"
                    className="link-btn"
                    onClick={() => setAuthScreen('login')}
                  >
                    Back to Login
                  </button>
                </div>

                <h1 className="login-headline" style={{ fontSize: 23 }}>
                  {forgotStep === 1 ? 'Verify Administrator' : 'Set New User Password'}
                </h1>
                <p className="login-subtitle">
                  {forgotStep === 1
                    ? 'Verify administrator credentials to unlock user password recovery.'
                    : 'Enter the athlete email or user ID and choose a new password (8+ chars, letters & numbers).'}
                </p>

                {forgotStep === 1 ? (
                  <form noValidate onSubmit={handleVerifyAdminStep} className="login-form-stack">
                    <div>
                      <label htmlFor="admin-rec-email" className="field-label">
                        Administrator Email
                      </label>
                      <div className="icon-input-wrap">
                        <span className="icon-input-prefix" aria-hidden="true">
                          <Mail size={16} />
                        </span>
                        <input
                          id="admin-rec-email"
                          type="email"
                          className="input-cosmic"
                          value={adminEmail}
                          onChange={(e) => setAdminEmail(e.target.value)}
                          placeholder="admin@ironlog.fit"
                        />
                      </div>
                    </div>

                    <div>
                      <label htmlFor="admin-rec-pwd" className="field-label">
                        Administrator Password
                      </label>
                      <div className="icon-input-wrap">
                        <span className="icon-input-prefix" aria-hidden="true">
                          <Lock size={16} />
                        </span>
                        <input
                          id="admin-rec-pwd"
                          type={showAdminPwd ? 'text' : 'password'}
                          className="input-cosmic"
                          value={adminPassword}
                          onChange={(e) => setAdminPassword(e.target.value)}
                          placeholder="Administrator password"
                        />
                        <button
                          type="button"
                          className="icon-input-suffix"
                          aria-label={showAdminPwd ? 'Hide password' : 'Show password'}
                          onClick={() => setShowAdminPwd((v) => !v)}
                        >
                          {showAdminPwd ? <EyeOff size={17} /> : <Eye size={17} />}
                        </button>
                      </div>
                    </div>

                    {forgotError && (
                      <div className="auth-banner-error" role="alert">
                        <AlertCircle size={15} />
                        <span>{forgotError}</span>
                      </div>
                    )}

                    <button
                      type="submit"
                      disabled={forgotBusy}
                      className="btn-neon-pill"
                      style={{ width: '100%' }}
                    >
                      {forgotBusy ? <Loader2 size={17} className="spin-icon" /> : <ShieldCheck size={17} />}
                      <span>{forgotBusy ? 'Verifying...' : 'Verify Admin'}</span>
                    </button>
                  </form>
                ) : (
                  <form noValidate onSubmit={handleCompleteResetStep} className="login-form-stack">
                    <div>
                      <label htmlFor="target-user-id" className="field-label">
                        Athlete Email or User ID
                      </label>
                      <div className="icon-input-wrap">
                        <span className="icon-input-prefix" aria-hidden="true">
                          <Mail size={16} />
                        </span>
                        <input
                          id="target-user-id"
                          type="text"
                          className="input-cosmic"
                          value={targetUserEmail}
                          onChange={(e) => setTargetUserEmail(e.target.value)}
                          placeholder="athlete@gmail.com"
                        />
                      </div>
                    </div>

                    <div>
                      <label htmlFor="reset-new-pwd" className="field-label">
                        New Password
                      </label>
                      <div className="icon-input-wrap">
                        <span className="icon-input-prefix" aria-hidden="true">
                          <KeyRound size={16} />
                        </span>
                        <input
                          id="reset-new-pwd"
                          type={showNewPwd ? 'text' : 'password'}
                          className="input-cosmic"
                          value={newPassword}
                          onChange={(e) => setNewPassword(e.target.value)}
                          placeholder="Minimum 8 chars + digits"
                        />
                        <button
                          type="button"
                          className="icon-input-suffix"
                          aria-label={showNewPwd ? 'Hide password' : 'Show password'}
                          onClick={() => setShowNewPwd((v) => !v)}
                        >
                          {showNewPwd ? <EyeOff size={17} /> : <Eye size={17} />}
                        </button>
                      </div>
                    </div>

                    <div>
                      <label htmlFor="reset-confirm-pwd" className="field-label">
                        Confirm Password
                      </label>
                      <div className="icon-input-wrap">
                        <span className="icon-input-prefix" aria-hidden="true">
                          <Lock size={16} />
                        </span>
                        <input
                          id="reset-confirm-pwd"
                          type={showNewPwd ? 'text' : 'password'}
                          className="input-cosmic"
                          value={confirmPassword}
                          onChange={(e) => setConfirmPassword(e.target.value)}
                          placeholder="Re-enter new password"
                        />
                      </div>
                    </div>

                    {forgotError && (
                      <div className="auth-banner-error" role="alert">
                        <AlertCircle size={15} />
                        <span>{forgotError}</span>
                      </div>
                    )}

                    {forgotSuccess && (
                      <div className="auth-banner-info" style={{ borderColor: 'rgba(34,197,94,0.45)', color: '#86efac' }}>
                        <CheckCircle2 size={15} />
                        <span>{forgotSuccess}</span>
                      </div>
                    )}

                    <button
                      type="submit"
                      disabled={forgotBusy}
                      className="btn-neon-pill"
                      style={{ width: '100%' }}
                    >
                      {forgotBusy ? <Loader2 size={17} className="spin-icon" /> : <KeyRound size={17} />}
                      <span>{forgotBusy ? 'Resetting...' : 'Reset Password'}</span>
                    </button>
                  </form>
                )}
              </motion.div>
            )}
          </AnimatePresence>
        </motion.div>

        {/* Right Stage: Real Transparent 3D Holographic Anatomy + Orbiting Dumbbells */}
        <motion.div
          initial={{ opacity: 0, scale: 0.96 }}
          animate={{ opacity: 1, scale: 1 }}
          transition={{ duration: 0.55, delay: 0.1 }}
          className="login-3d-stage"
        >
          <div className="login-3d-aura" aria-hidden="true" />
          <Suspense fallback={<div className="hero-3d-shimmer" />}>
            <LazyHeroHologram3DCanvas mode="login" height={560} />
          </Suspense>
          <div className="login-3d-caption">
            <span>Drag to orbit 3D telemetry hologram</span>
          </div>
        </motion.div>
      </div>
    </div>
  );
}
