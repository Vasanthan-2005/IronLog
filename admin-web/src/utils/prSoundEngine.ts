/**
 * Web Audio API motivational synthesizer for PR & Achievement feedback in IronLog Admin Studio.
 * Plays rich multi-voice chords cleanly without bundling heavy MP3 files or external CDN audio.
 */

export type PrSoundKey = 'victory' | 'power_up' | 'beast_mode' | 'champion';

export interface PrSoundOption {
  key: PrSoundKey;
  title: string;
  subtitle: string;
  badge: string;
}

export const PR_SOUND_OPTIONS: PrSoundOption[] = [
  { key: 'victory', title: 'Victory', subtitle: 'Epic & Inspiring', badge: 'Brass Fanfare' },
  { key: 'power_up', title: 'Power Up', subtitle: 'Energetic', badge: 'Electric Synth' },
  { key: 'beast_mode', title: 'Beast Mode', subtitle: 'Intense', badge: 'Power Impact' },
  { key: 'champion', title: 'Champion', subtitle: 'Cinematic', badge: 'Arena Swell' },
];

export interface SoundPreferenceState {
  prSoundKey: PrSoundKey;
  prSoundEnabled: boolean;
  prSoundVolume: number;
}

let sharedCtx: AudioContext | null = null;
let lastPlaybackStamp = 0;

function getAudioContext(): AudioContext | null {
  if (typeof window === 'undefined') return null;
  const Ctor =
    window.AudioContext ||
    (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
  if (!Ctor) return null;
  if (!sharedCtx || sharedCtx.state === 'closed') {
    sharedCtx = new Ctor();
  }
  if (sharedCtx.state === 'suspended') {
    void sharedCtx.resume().catch(() => {});
  }
  return sharedCtx;
}

interface SynthStep {
  freqs: number[];
  startOffsetSec: number;
  durationSec: number;
  type: OscillatorType;
  weight?: number;
}

const SOUND_PATTERNS: Record<PrSoundKey, SynthStep[]> = {
  victory: [
    { freqs: [392.0, 783.99], startOffsetSec: 0.0, durationSec: 0.13, type: 'triangle', weight: 0.8 },
    { freqs: [523.25, 261.63], startOffsetSec: 0.11, durationSec: 0.13, type: 'triangle', weight: 0.85 },
    { freqs: [659.25, 329.63], startOffsetSec: 0.22, durationSec: 0.14, type: 'sawtooth', weight: 0.5 },
    { freqs: [783.99, 392.0], startOffsetSec: 0.34, durationSec: 0.15, type: 'sawtooth', weight: 0.55 },
    { freqs: [1046.5, 783.99, 523.25, 261.63], startOffsetSec: 0.47, durationSec: 0.62, type: 'triangle', weight: 1.0 },
  ],
  power_up: [
    { freqs: [587.33], startOffsetSec: 0.0, durationSec: 0.08, type: 'square', weight: 0.45 },
    { freqs: [739.99], startOffsetSec: 0.07, durationSec: 0.08, type: 'square', weight: 0.48 },
    { freqs: [880.0], startOffsetSec: 0.14, durationSec: 0.09, type: 'sawtooth', weight: 0.5 },
    { freqs: [1174.66], startOffsetSec: 0.22, durationSec: 0.1, type: 'sawtooth', weight: 0.55 },
    { freqs: [1479.98, 739.99], startOffsetSec: 0.31, durationSec: 0.12, type: 'triangle', weight: 0.78 },
    { freqs: [1760.0, 1174.66, 880.0], startOffsetSec: 0.42, durationSec: 0.38, type: 'triangle', weight: 0.9 },
  ],
  beast_mode: [
    { freqs: [82.41, 164.81, 246.94], startOffsetSec: 0.0, durationSec: 0.16, type: 'sawtooth', weight: 0.75 },
    { freqs: [98.0, 196.0, 293.66], startOffsetSec: 0.14, durationSec: 0.15, type: 'sawtooth', weight: 0.78 },
    { freqs: [123.47, 246.94, 369.99], startOffsetSec: 0.28, durationSec: 0.16, type: 'sawtooth', weight: 0.82 },
    { freqs: [164.81, 329.63, 493.88, 659.25], startOffsetSec: 0.43, durationSec: 0.55, type: 'sawtooth', weight: 0.92 },
  ],
  champion: [
    { freqs: [349.23, 174.61], startOffsetSec: 0.0, durationSec: 0.15, type: 'triangle', weight: 0.75 },
    { freqs: [440.0, 220.0], startOffsetSec: 0.13, durationSec: 0.15, type: 'triangle', weight: 0.8 },
    { freqs: [523.25, 261.63], startOffsetSec: 0.26, durationSec: 0.16, type: 'triangle', weight: 0.85 },
    { freqs: [659.25, 329.63], startOffsetSec: 0.4, durationSec: 0.18, type: 'sine', weight: 0.9 },
    { freqs: [698.46, 523.25, 880.0, 1046.5], startOffsetSec: 0.56, durationSec: 0.65, type: 'triangle', weight: 1.0 },
  ],
};

export function playMotivationalSound(
  soundKey: PrSoundKey,
  volumePercent = 70,
  { forcePreview = false }: { forcePreview?: boolean } = {},
): boolean {
  const nowStamp = Date.now();
  if (!forcePreview && nowStamp - lastPlaybackStamp < 1200) {
    return false;
  }
  const safeVol = Math.max(0, Math.min(100, Number(volumePercent) || 0)) / 100;
  if (safeVol <= 0.005) return false;

  const ctx = getAudioContext();
  if (!ctx) return false;
  lastPlaybackStamp = nowStamp;

  const steps = SOUND_PATTERNS[soundKey] || SOUND_PATTERNS.champion;
  const master = ctx.createGain();
  master.gain.value = safeVol * 0.42;

  const filter = ctx.createBiquadFilter();
  filter.type = 'lowpass';
  filter.frequency.value = soundKey === 'beast_mode' ? 2400 : 4800;
  filter.Q.value = 1.1;

  master.connect(filter);
  filter.connect(ctx.destination);

  const base = ctx.currentTime + 0.02;
  for (const step of steps) {
    const start = base + step.startOffsetSec;
    const stop = start + step.durationSec;
    const perVoiceGain = (step.weight ?? 0.7) / Math.max(1, step.freqs.length);

    const stepEnv = ctx.createGain();
    stepEnv.gain.setValueAtTime(0.0001, start);
    stepEnv.gain.linearRampToValueAtTime(perVoiceGain, start + 0.015);
    stepEnv.gain.exponentialRampToValueAtTime(0.001, stop);
    stepEnv.connect(master);

    for (const freq of step.freqs) {
      const osc = ctx.createOscillator();
      osc.type = step.type;
      osc.frequency.setValueAtTime(freq, start);
      osc.connect(stepEnv);
      osc.start(start);
      osc.stop(stop + 0.02);
    }
  }
  return true;
}

export function playPrIfEnabled(
  pref: SoundPreferenceState,
): boolean {
  if (!pref.prSoundEnabled || pref.prSoundVolume <= 0) return false;
  return playMotivationalSound(pref.prSoundKey, pref.prSoundVolume, {
    forcePreview: false,
  });
}
