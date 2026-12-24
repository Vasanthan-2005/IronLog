import * as THREE from 'three';

/**
 * Colours and light of the 3D body, the same as in the IronLog app.
 * This is a port of mobile/lib/core/anatomy/anatomy_tint.dart and
 * anatomy_theme_palette.dart: change them together.
 */

type Rgb = [number, number, number];

/** Linear red, green and blue factor, then linear red, green and blue glow. */
export type BodyMaterialValues = [number, number, number, number, number, number];

/** The surface texture stores brightness divided by this, so white tendons keep their detail. */
const TEXTURE_RANGE = 1.6;

/** Colour of the body where nothing is trained. */
const NATURAL_WHITE: Rgb = [1.0, 0.985, 0.962];

const UNSELECTED_SHADE = 0.42;
const SELECTED_SHADE = 1.1;
const HOVER_SHADE = 1.22;

/** Muscles that lie completely under clothing colour the fabric fully. */
const COVERED_GROUPS = new Set(['glutes', 'chest']);
const SHINE_THROUGH = 0.4;

const HEAT = {
  dark: { low: '#fcd34d', mid: '#fb923c', high: '#ef4444' },
  light: { low: '#f59e0b', mid: '#ea580c', high: '#dc2626' },
} as const;

const clamp = (v: number, min: number, max: number) => Math.min(max, Math.max(min, v));

const hexToRgb = (hex: string): Rgb => [
  parseInt(hex.slice(1, 3), 16) / 255,
  parseInt(hex.slice(3, 5), 16) / 255,
  parseInt(hex.slice(5, 7), 16) / 255,
];

const mix = (a: Rgb, b: Rgb, t: number) => a.map((v, i) => v + (b[i] - v) * t) as Rgb;

const toLinear = (c: number) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);

const luminosity = (c: Rgb) => 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2];

/** Translucent highlight colour, or null when the muscle is not trained. */
function overlayForScore(
  score: number,
  themeMode: 'dark' | 'light',
): { color: Rgb; alpha: number } | null {
  if (score <= 0.01) return null;
  const heat = HEAT[themeMode];
  const s = clamp(score, 0.14, 1);
  const color =
    s < 0.42
      ? mix(hexToRgb(heat.low), hexToRgb(heat.mid), s / 0.42)
      : mix(hexToRgb(heat.mid), hexToRgb(heat.high), clamp((s - 0.42) / 0.58, 0, 1));
  return { color, alpha: clamp(0.34 + s * 0.34, 0.34, 0.68) };
}

/** The "color" blend mode: hue and saturation of a colour with another brightness. */
function withLuminosity(c: Rgb, target: number): Rgb {
  let v = c.map((x) => x + target - luminosity(c)) as Rgb;
  const low = Math.min(...v);
  const high = Math.max(...v);
  if (low < 0) v = v.map((x) => target + ((x - target) * target) / (target - low)) as Rgb;
  if (high > 1) {
    v = v.map((x) => target + ((x - target) * (1 - target)) / (high - target)) as Rgb;
  }
  return v;
}

/** What the 2D map of the app shows where the picture has this brightness (0..1). */
function onGrey(color: Rgb, alpha: number, grey: number): Rgb {
  const hueAlpha = clamp(alpha * 1.42 + 0.22, 0.72, 1);
  const fillAlpha = clamp(alpha * 0.68 + 0.16, 0.32, 0.72);
  const glazeAlpha = clamp(alpha * 0.54, 0.2, 0.46);
  const hue = withLuminosity(color, grey);
  return color.map((c, i) => {
    let v = grey + (hue[i] - grey) * hueAlpha;
    v += (c - v) * fillAlpha;
    const glaze = v <= 0.5 ? 2 * v * c : 1 - 2 * (1 - v) * (1 - c);
    return clamp(v + (glaze - v) * glazeAlpha, 0, 1);
  }) as Rgb;
}

function plain(shade: number): BodyMaterialValues {
  const [r, g, b] = NATURAL_WHITE.map((c) => c * TEXTURE_RANGE * shade);
  return [r, g, b, 0, 0, 0];
}

/** Fits factor and glow so that dark and bright spots get the colour of the 2D map. */
function tinted(
  overlay: { color: Rgb; alpha: number },
  shade: number,
  dark: number,
  bright: number,
  amount: number,
): BodyMaterialValues {
  const atDark = onGrey(overlay.color, overlay.alpha, dark);
  const atBright = onGrey(overlay.color, overlay.alpha, bright);
  const x0 = toLinear(dark);
  const x1 = toLinear(bright);
  const out: BodyMaterialValues = [0, 0, 0, 0, 0, 0];
  for (let i = 0; i < 3; i++) {
    const y0 = toLinear(atDark[i]);
    const factor = Math.max(0, (toLinear(atBright[i]) - y0) / (x1 - x0));
    const glow = Math.max(0, y0 - factor * x0);
    out[i] = (1 - amount + factor * amount) * TEXTURE_RANGE * shade;
    out[i + 3] = glow * amount * shade;
  }
  return out;
}

export interface MuscleState {
  muscleSlug: string;
  score: number;
  selected: boolean;
  hovered: boolean;
}

/** Colour of one part of the body. Without a muscle it is plain skin or fabric. */
export function bodyMaterialValues(
  part: { isFabric: boolean; hasOwnColours?: boolean; muscle?: MuscleState },
  themeMode: 'dark' | 'light',
  anySelected: boolean,
): BodyMaterialValues {
  const { muscle, isFabric } = part;
  let shade = anySelected ? UNSELECTED_SHADE : 1;
  if (part.hasOwnColours) return [shade, shade, shade, 0, 0, 0];
  if (!muscle) return plain(shade);
  if (muscle.selected) shade = SELECTED_SHADE;
  if (muscle.hovered) shade *= HOVER_SHADE;

  const overlay = overlayForScore(muscle.score, themeMode);
  if (!overlay) return plain(shade);
  // A trained muscle keeps its exact colour when it is selected.
  const colourShade = muscle.hovered ? shade : Math.min(shade, 1);
  if (!isFabric) return tinted(overlay, colourShade, 0.45, 0.65, 1);
  const amount = COVERED_GROUPS.has(muscle.muscleSlug) ? 1 : SHINE_THROUGH;
  return tinted(overlay, colourShade, 0.15, 0.3, amount);
}

/** Whether a part of the model is clothing, from the name of its material. */
export const isFabricMaterial = (name: string) => name.startsWith('cloth_mat_');

/** Whether a part keeps the colours of its texture: hair and eyes. */
export const hasOwnColours = (name: string) => name.startsWith('prop_');

/** Matte material with the drawn muscle fibres of the model; hair has cut-out strands. */
export function createBodyMaterial(source: THREE.Material | undefined): THREE.MeshLambertMaterial {
  const from = source as THREE.MeshStandardMaterial | undefined;
  return new THREE.MeshLambertMaterial({
    map: from?.map ?? null,
    alphaTest: from?.alphaTest ?? 0,
    side: from?.side ?? THREE.FrontSide,
  });
}

export function applyBodyMaterialValues(
  material: THREE.MeshLambertMaterial,
  [r, g, b, glowR, glowG, glowB]: BodyMaterialValues,
): void {
  material.color.setRGB(r, g, b);
  material.emissive.setRGB(glowR, glowG, glowB);
}

/**
 * Soft studio light. Turn the group with the camera before each picture, so that the body
 * is lit the same from every side.
 */
export function createStudioLight(): THREE.Group {
  const studio = new THREE.Group();
  studio.add(new THREE.AmbientLight('#ffffff', 0.27 * Math.PI));
  const lights: [number, Rgb][] = [
    [0.48, [-0.3, 0.5, 0.81]],
    [0.34, [0.42, 0.2, 0.885]],
  ];
  for (const [strength, from] of lights) {
    const light = new THREE.DirectionalLight('#ffffff', strength * Math.PI);
    light.position.set(...from);
    studio.add(light, light.target);
  }
  return studio;
}
