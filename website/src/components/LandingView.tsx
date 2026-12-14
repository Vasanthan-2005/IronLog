import React from 'react';
import { motion } from 'framer-motion';
import {
  Activity,
  ArrowRight,
  ChevronDown,
  Cpu,
  Dumbbell,
  ShieldCheck,
  Sparkles,
  TrendingUp,
  Trophy,
  Zap,
} from 'lucide-react';

const PLATFORM_PILLARS = [
  { icon: Activity, label: 'Track Workouts' },
  { icon: TrendingUp, label: 'Analyze Progress' },
  { icon: Trophy, label: 'Reach New PRs' },
];

const FEATURE_MODULES = [
  {
    icon: Dumbbell,
    title: 'Precision Volume Engine',
    body: 'Track weighted barbell loads, repetition output, and isometric hold durations with zero cross-unit distortion.',
  },
  {
    icon: Sparkles,
    title: 'Interactive Muscle Intelligence',
    body: 'Tap any muscle group across full 360-degree anatomy views to inspect activation causes, sets, and progression.',
  },
  {
    icon: ShieldCheck,
    title: 'Offline-First Cloud Sync',
    body: 'Log sets anywhere on device storage with automatic cloud reconciliation, deduplication, and zero lost records.',
  },
  {
    icon: Cpu,
    title: 'AI Vision Nutrition',
    body: 'Combine photographic meal recognition with verified IFCT & USDA nutritional baselines and daily macro targets.',
  },
];

export function LandingView({ onGoToLogin }: { onGoToLogin: () => void }) {
  const scrollToFeatures = () => {
    document.getElementById('platform-capabilities')?.scrollIntoView({ behavior: 'smooth' });
  };

  return (
    <div className="landing-page-root">
      {/* Full-bleed Studio Athlete Hero (zero clunky 3D overlays) */}
      <section className="landing-hero-section">
        <div className="landing-backdrop" aria-hidden="true" />
        <div className="landing-scrim" aria-hidden="true" />
        <div className="landing-particles" aria-hidden="true" />

        <header className="landing-nav">
          <motion.div
            className="brand-lockup"
            initial={{ opacity: 0, x: -14 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ duration: 0.35 }}
          >
            <div className="brand-pulse-icon" aria-hidden="true">
              <Activity size={18} strokeWidth={2.5} />
            </div>
            <div>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <span>IronLog</span>
                <span className="badge-chip">PRO</span>
              </div>
              <div className="brand-micro-tag">ATHLETIC TELEMETRY</div>
            </div>
          </motion.div>

          <motion.button
            type="button"
            className="nav-pill"
            initial={{ opacity: 0, x: 14 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ duration: 0.35 }}
            onClick={onGoToLogin}
            style={{
              padding: '9px 18px',
              borderColor: 'rgba(139, 92, 246, 0.45)',
              background: 'rgba(15, 23, 42, 0.72)',
              color: '#f8fafc',
              backdropFilter: 'blur(12px)',
            }}
          >
            Login <ArrowRight size={14} style={{ marginLeft: 4, verticalAlign: '-2px' }} />
          </motion.button>
        </header>

        <main className="landing-content">
          <div className="landing-hero-copy">
            <motion.div
              className="hero-badge-pill"
              initial={{ opacity: 0, y: 12 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.35 }}
            >
              <Zap size={12} />
              <span>IRONLOG FITNESS PLATFORM · CLOUD CONSOLE</span>
            </motion.div>

            <motion.h1
              className="landing-h1"
              initial={{ opacity: 0, y: 18 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.42, delay: 0.06 }}
            >
              STRONGER
              <br />
              THAN <span className="landing-h1-accent">YESTERDAY.</span>
            </motion.h1>

            <motion.p
              className="landing-sub"
              initial={{ opacity: 0, y: 18 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.42, delay: 0.12 }}
            >
              Track your workouts. Understand your body. Transform your performance.
            </motion.p>

            <motion.div
              initial={{ opacity: 0, y: 16 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.42, delay: 0.18 }}
              style={{ display: 'flex', flexWrap: 'wrap', gap: 14, alignItems: 'center' }}
            >
              <button
                type="button"
                className="btn-neon-pill"
                onClick={onGoToLogin}
                data-testid="landing-login-cta"
              >
                <span>Login</span>
                <ArrowRight size={17} />
              </button>

              <button
                type="button"
                className="ghost-nav-link"
                onClick={scrollToFeatures}
                style={{ padding: '12px 20px', fontSize: 13 }}
              >
                <span>Platform Capabilities</span>
                <ChevronDown size={14} />
              </button>
            </motion.div>

            <motion.div
              className="landing-pillars"
              initial={{ opacity: 0, y: 16 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.42, delay: 0.24 }}
            >
              {PLATFORM_PILLARS.map((item) => {
                const Icon = item.icon;
                return (
                  <div key={item.label} className="landing-pillar">
                    <span className="landing-pillar-icon" aria-hidden="true">
                      <Icon size={16} />
                    </span>
                    <span>{item.label}</span>
                  </div>
                );
              })}
            </motion.div>
          </div>
        </main>

        <button
          type="button"
          className="landing-scroll-btn"
          onClick={scrollToFeatures}
          aria-label="Scroll to platform capabilities"
        >
          <span>Explore Platform</span>
          <ChevronDown size={16} />
        </button>
      </section>

      {/* Architectural Platform Capabilities */}
      <section id="platform-capabilities" className="landing-features-section">
        <div className="landing-features-inner">
          <div style={{ marginBottom: 28 }}>
            <div className="hero-badge-pill">SYSTEM ARCHITECTURE</div>
            <h2 style={{ fontSize: 30, fontWeight: 900, margin: '8px 0 8px', letterSpacing: '-0.02em' }}>
              Built for Serious Strength &amp; Nutrition Telemetry
            </h2>
            <p className="text-muted" style={{ maxWidth: 620, margin: 0, fontSize: 15 }}>
              Unified offline-first mobile training logs synchronized directly with real-time anatomical volume analytics.
            </p>
          </div>

          <div className="landing-feature-grid">
            {FEATURE_MODULES.map((mod, idx) => {
              const Icon = mod.icon;
              return (
                <motion.div
                  key={mod.title}
                  className="glass-card glass-card-glow"
                  initial={{ opacity: 0, y: 20 }}
                  whileInView={{ opacity: 1, y: 0 }}
                  viewport={{ once: true, amount: 0.2 }}
                  transition={{ duration: 0.32, delay: idx * 0.06 }}
                  style={{ display: 'flex', flexDirection: 'column', gap: 10 }}
                >
                  <div className="kpi-icon-badge badge-violet" style={{ width: 40, height: 40 }}>
                    <Icon size={18} />
                  </div>
                  <h3 style={{ margin: 0, fontSize: 16, fontWeight: 800 }}>{mod.title}</h3>
                  <p className="text-xs text-muted" style={{ margin: 0, lineHeight: 1.55 }}>
                    {mod.body}
                  </p>
                </motion.div>
              );
            })}
          </div>

          <div className="landing-cta-strip">
            <div>
              <strong style={{ fontSize: 16 }}>Ready to inspect synced athlete progress?</strong>
              <div className="text-xs text-muted" style={{ marginTop: 2 }}>
                Authenticate into the IronLog Cloud Command Center.
              </div>
            </div>
            <button type="button" className="btn-neon-pill" onClick={onGoToLogin}>
              <span>Enter Dashboard</span>
              <ArrowRight size={16} />
            </button>
          </div>
        </div>
      </section>
    </div>
  );
}
