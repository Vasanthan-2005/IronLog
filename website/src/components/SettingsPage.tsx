import React, { useState } from 'react';
import {
  ArrowRight,
  Award,
  Bell,
  Check,
  Flame,
  Info,
  LogOut,
  Music,
  Palette,
  Pause,
  Play,
  Shield,
  Trophy,
  User,
  Volume2,
  Zap,
} from 'lucide-react';
import {
  ADMIN_API_BASE_URL,
  AdminAuthRevokedError,
  AdminSession,
  AdminSoundPreferences,
  saveAdminPreferences,
} from '../api';
import {
  playMotivationalSound,
  PR_SOUND_OPTIONS,
  PrSoundKey,
} from '../utils/prSoundEngine';
import { HoloCard } from './HoloCard';

type SettingsSection =
  | 'profile'
  | 'notifications'
  | 'sounds'
  | 'appearance'
  | 'privacy'
  | 'about';

export function SettingsPage({
  session,
  themeMode,
  onToggleTheme,
  soundPrefs,
  onChangeSoundPrefs,
  onLogout,
  onAuthExpired,
}: {
  session: AdminSession;
  themeMode: 'dark' | 'light';
  onToggleTheme: (next: 'dark' | 'light') => void;
  soundPrefs: AdminSoundPreferences;
  onChangeSoundPrefs: (next: AdminSoundPreferences) => void;
  onLogout: () => Promise<void>;
  onAuthExpired: () => void;
}) {
  const [section, setSection] = useState<SettingsSection>('sounds');
  const [draftSound, setDraftSound] = useState<AdminSoundPreferences>(soundPrefs);
  const [saving, setSaving] = useState(false);
  const [saveMessage, setSaveMessage] = useState('');
  const [loggingOut, setLoggingOut] = useState(false);
  const [playingKey, setPlayingKey] = useState<PrSoundKey | null>(null);

  const handlePreview = (key: PrSoundKey) => {
    setPlayingKey(key);
    playMotivationalSound(key, draftSound.prSoundVolume, { forcePreview: true });
    window.setTimeout(() => {
      setPlayingKey((cur) => (cur === key ? null : cur));
    }, 850);
  };

  const handleSaveSound = async () => {
    setSaving(true);
    setSaveMessage('');
    try {
      const saved = await saveAdminPreferences(session.accessToken, draftSound);
      onChangeSoundPrefs(saved);
      setDraftSound(saved);
      setSaveMessage('Saved to cloud preferences');
    } catch (err) {
      if (err instanceof AdminAuthRevokedError) {
        onAuthExpired();
        return;
      }
      onChangeSoundPrefs(draftSound);
      setSaveMessage('Saved locally (sync pending)');
    } finally {
      setSaving(false);
    }
  };

  const menuItems = [
    { id: 'profile' as const, label: 'Profile', icon: User },
    { id: 'notifications' as const, label: 'Notifications', icon: Bell },
    { id: 'sounds' as const, label: 'Sounds', icon: Music },
    { id: 'appearance' as const, label: 'Appearance', icon: Palette },
    { id: 'privacy' as const, label: 'Privacy', icon: Shield },
    { id: 'about' as const, label: 'About', icon: Info },
  ];

  return (
    <div>
      <div className="page-header-row">
        <div>
          <h1 className="page-title">Settings</h1>
          <p className="page-sub">Configure motivational audio themes, appearance, and admin preferences.</p>
        </div>
      </div>

      <div className="settings-shell">
        <div className="glass-card settings-menu-card">
          {menuItems.map(({ id, label, icon: Icon }) => (
            <button
              key={id}
              type="button"
              className={`sidebar-item ${section === id ? 'active' : ''}`}
              onClick={() => setSection(id)}
            >
              <Icon size={16} />
              <span>{label}</span>
            </button>
          ))}
        </div>

        <HoloCard glow interactive={false}>
          {section === 'sounds' && (
            <div>
              <div className="section-header-row">
                <div>
                  <h2 className="section-title" style={{ fontSize: 20 }}>Sound Settings</h2>
                  <div className="text-xs text-muted">Choose your PR &amp; Achievement sound</div>
                </div>
                <button
                  type="button"
                  disabled={saving}
                  className="btn-neon-pill"
                  style={{ padding: '10px 20px', fontSize: 13 }}
                  onClick={handleSaveSound}
                >
                  <span>{saving ? 'Saving...' : 'Save Changes'}</span>
                  {!saving && <ArrowRight size={15} />}
                </button>
              </div>

              {saveMessage && (
                <div className="status-badge active" style={{ marginBottom: 14 }}>
                  <Check size={13} /> {saveMessage}
                </div>
              )}

              <div className="sound-cards-grid">
                {PR_SOUND_OPTIONS.map((opt) => {
                  const selected = draftSound.prSoundKey === opt.key;
                  const playing = playingKey === opt.key;
                  const Icon =
                    opt.key === 'victory'
                      ? Trophy
                      : opt.key === 'power_up'
                      ? Zap
                      : opt.key === 'beast_mode'
                      ? Flame
                      : Award;
                  const iconColor =
                    opt.key === 'victory'
                      ? '#facc15'
                      : opt.key === 'power_up'
                      ? '#38bdf8'
                      : opt.key === 'beast_mode'
                      ? '#fb923c'
                      : '#c084fc';
                  return (
                    <div
                      key={opt.key}
                      role="button"
                      tabIndex={0}
                      className={`sound-option-card ${selected ? 'selected' : ''}`}
                      onClick={() =>
                        setDraftSound((prev) => ({ ...prev, prSoundKey: opt.key }))
                      }
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' || e.key === ' ') {
                          e.preventDefault();
                          setDraftSound((prev) => ({ ...prev, prSoundKey: opt.key }));
                        }
                      }}
                    >
                      {selected && (
                        <div className="sound-check-dot">
                          <Check size={12} strokeWidth={3} />
                        </div>
                      )}

                      <div
                        style={{
                          width: 46,
                          height: 46,
                          borderRadius: 13,
                          display: 'grid',
                          placeItems: 'center',
                          background: 'rgba(139, 92, 246, 0.14)',
                          border: `1px solid ${iconColor}44`,
                          color: iconColor,
                        }}
                      >
                        <Icon size={22} />
                      </div>

                      <div>
                        <div style={{ fontWeight: 800, fontSize: 15 }}>{opt.title}</div>
                        <div className="text-xs text-muted">{opt.subtitle}</div>
                      </div>

                      <button
                        type="button"
                        className="sound-play-circle"
                        aria-label={`Preview ${opt.title}`}
                        title={`Preview ${opt.title}`}
                        onClick={(e) => {
                          e.stopPropagation();
                          handlePreview(opt.key);
                        }}
                      >
                        {playing ? <Pause size={14} /> : <Play size={14} style={{ marginLeft: 1 }} />}
                      </button>
                    </div>
                  );
                })}
              </div>

              <div style={{ marginTop: 24 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', marginBottom: 8 }}>
                  <strong style={{ fontSize: 13, display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                    <Volume2 size={15} color="#a78bfa" /> Volume
                  </strong>
                  <span className="text-xs text-muted">{draftSound.prSoundVolume}%</span>
                </div>
                <input
                  type="range"
                  min={0}
                  max={100}
                  step={5}
                  disabled={!draftSound.prSoundEnabled}
                  value={draftSound.prSoundVolume}
                  onChange={(e) =>
                    setDraftSound((prev) => ({
                      ...prev,
                      prSoundVolume: Number(e.target.value),
                    }))
                  }
                  className="volume-slider"
                />
              </div>

              <div
                style={{
                  marginTop: 18,
                  paddingTop: 14,
                  borderTop: '1px solid var(--border-subtle)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                }}
              >
                <label style={{ display: 'flex', alignItems: 'center', gap: 10, cursor: 'pointer', fontWeight: 600, fontSize: 13 }}>
                  <input
                    type="checkbox"
                    checked={!draftSound.prSoundEnabled}
                    onChange={(e) =>
                      setDraftSound((prev) => ({
                        ...prev,
                        prSoundEnabled: !e.target.checked,
                      }))
                    }
                  />
                  Mute Sounds
                </label>
                <button
                  type="button"
                  className="nav-pill"
                  onClick={() => handlePreview(draftSound.prSoundKey)}
                >
                  Test Current Sound
                </button>
              </div>
            </div>
          )}

          {section === 'profile' && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
              <h2 className="section-title" style={{ fontSize: 19 }}>Administrator Account</h2>
              <div className="pr-timeline-row">
                <span className="text-muted" style={{ flex: 1 }}>Administrator Email</span>
                <strong>{session.admin.email}</strong>
              </div>
              <div className="pr-timeline-row">
                <span className="text-muted" style={{ flex: 1 }}>Role</span>
                <span className="status-badge active">{session.admin.role}</span>
              </div>
              <div className="pr-timeline-row">
                <span className="text-muted" style={{ flex: 1 }}>Backend Endpoint</span>
                <code style={{ fontSize: 12 }}>{ADMIN_API_BASE_URL}</code>
              </div>
              <div style={{ marginTop: 10 }}>
                <button
                  type="button"
                  disabled={loggingOut}
                  className="nav-pill"
                  style={{
                    color: '#f87171',
                    borderColor: 'rgba(239, 68, 68, 0.4)',
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: 6,
                  }}
                  onClick={async () => {
                    setLoggingOut(true);
                    await onLogout();
                  }}
                >
                  <LogOut size={14} />
                  <span>{loggingOut ? 'Signing Out...' : 'Logout Session'}</span>
                </button>
              </div>
            </div>
          )}

          {section === 'notifications' && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <h2 className="section-title" style={{ fontSize: 19 }}>Achievement &amp; Event Alerts</h2>
              <p className="text-xs text-muted">
                Audio feedback automatically plays once when viewing newly detected PR milestones if sound is unmuted.
              </p>
              <label className="pr-timeline-row" style={{ cursor: 'pointer' }}>
                <span style={{ flex: 1, fontWeight: 600 }}>Enable Achievement &amp; PR Audio Alerts</span>
                <input
                  type="checkbox"
                  checked={draftSound.prSoundEnabled}
                  onChange={(e) =>
                    setDraftSound((prev) => ({ ...prev, prSoundEnabled: e.target.checked }))
                  }
                />
              </label>
              <div>
                <button type="button" className="btn-neon-pill" onClick={handleSaveSound}>
                  Save Alert Preference
                </button>
              </div>
            </div>
          )}

          {section === 'appearance' && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
              <h2 className="section-title" style={{ fontSize: 19 }}>Appearance &amp; 3D Color Adaptation</h2>
              <p className="text-xs text-muted">
                Muscular activation shades and glass cards adapt automatically to your active theme.
              </p>
              <div className="toolbar-row">
                <button
                  type="button"
                  className={`nav-pill ${themeMode === 'dark' ? 'active' : ''}`}
                  onClick={() => onToggleTheme('dark')}
                >
                  Cosmic Dark Mode
                </button>
                <button
                  type="button"
                  className={`nav-pill ${themeMode === 'light' ? 'active' : ''}`}
                  onClick={() => onToggleTheme('light')}
                >
                  Clean Light Mode
                </button>
              </div>
            </div>
          )}

          {section === 'privacy' && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <h2 className="section-title" style={{ fontSize: 19 }}>Security &amp; Session Persistence</h2>
              <p className="text-xs text-muted">
                Sessions persist smoothly via sliding refresh tokens until you explicitly log out. Admin endpoints validate JWT signatures server-side and audit-log password reset verification attempts.
              </p>
            </div>
          )}

          {section === 'about' && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              <h2 className="section-title" style={{ fontSize: 19 }}>IronLog Fitness Platform</h2>
              <div className="text-xs text-muted">
                Offline-first Android &amp; Cloud Telemetry Control Center · Optimized Interactive 3D Anatomy
              </div>
            </div>
          )}
        </HoloCard>
      </div>
    </div>
  );
}
