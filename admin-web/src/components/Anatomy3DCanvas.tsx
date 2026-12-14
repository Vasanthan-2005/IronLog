import { useEffect, useMemo, useRef, useState } from 'react';
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import type { AnatomyProfileDto } from '../api';

interface ManifestRegion {
  id: string;
  nodeName: string;
  subKey: string;
  materialName: string;
  muscleSlug: string;
  label: string;
  side: string;
  focusTarget: number[];
  focusDir: number[];
}

interface ManifestData {
  version: number;
  regions: ManifestRegion[];
}

type ViewPreset = 'front' | 'back' | 'left' | 'right' | 'reset';

const CAMERA_PRESETS: Record<ViewPreset, [number, number, number]> = {
  front: [0, 0.14, 1.02],
  back: [0, 0.14, -1.02],
  left: [1.02, 0.14, 0],
  right: [-1.02, 0.14, 0],
  reset: [0.36, 0.18, 0.96],
};

function lerp(a: number, b: number, t: number) {
  return a + (b - a) * t;
}

/**
 * Cohesive anatomical colour palette for both dark obsidian and clean studio light themes.
 * Uses realistic warm muscle base shades with crisp tonal separation between untrained,
 * lightly, moderately, and highly trained muscle groups.
 */
function getHeatPalette(themeMode: 'dark' | 'light') {
  if (themeMode === 'light') {
    return {
      low: new THREE.Color(0xf59e0b), // Light yellow/orange
      mid: new THREE.Color(0xea580c), // Orange
      high: new THREE.Color(0xdc2626), // Red
      inactive: new THREE.Color(0xd6cbc2),
      context: new THREE.Color(0xc5bab1),
      bone: new THREE.Color(0xede5dc),
      shorts: new THREE.Color(0x283244),
      bgTop: '#f2f5fa',
      bgBottom: '#dde4ef',
      silhouetteStroke: '#94a3b8',
    };
  }
  return {
    low: new THREE.Color(0xfcd34d), // Light yellow/orange
    mid: new THREE.Color(0xfb923c), // Moderate orange
    high: new THREE.Color(0xef4444), // High red
    inactive: new THREE.Color(0x635554),
    context: new THREE.Color(0x4c403f),
    bone: new THREE.Color(0xb0a599),
    shorts: new THREE.Color(0x1b212d),
    bgTop: '#0d1526',
    bgBottom: '#060a14',
    silhouetteStroke: '#334155',
  };
}

function scoreToHeatColor(score: number, isSecondary: boolean, themeMode: 'dark' | 'light'): THREE.Color {
  const palette = getHeatPalette(themeMode);
  if (score <= 0.01) return palette.inactive;
  const effective = isSecondary
    ? Math.max(0.14, Math.min(0.7, score * 0.72))
    : Math.max(0.16, Math.min(1.0, score));
  const pure = effective < 0.42
    ? palette.low.clone().lerp(palette.mid, effective / 0.42)
    : palette.mid.clone().lerp(palette.high, Math.min(1, (effective - 0.42) / 0.58));
  // Soft translucent visual wash over sculpted anatomical base so striation and muscle lines stay crisp.
  const washAlpha = Math.max(0.38, Math.min(0.74, 0.38 + effective * 0.36));
  return palette.inactive.clone().lerp(pure, washAlpha);
}

function scoreForParentOrFallback(profile: AnatomyProfileDto | null, slug: string): number {
  if (!profile) return 0;
  return profile.parentScores[slug] || 0;
}

export function Anatomy3DCanvas({
  bodyModel = 'male',
  profile,
  themeMode = 'dark',
  selectedSubKey,
  onSelectMuscle,
  hasWorkoutDataInRange = true,
  rangeEmptyHint,
  onSwitchAllTime,
}: {
  bodyModel?: 'male' | 'female';
  profile: AnatomyProfileDto | null;
  themeMode?: 'dark' | 'light';
  selectedSubKey?: string | null;
  onSelectMuscle?: (subKey: string | null, label?: string, muscleSlug?: string) => void;
  hasWorkoutDataInRange?: boolean;
  rangeEmptyHint?: string | null;
  onSwitchAllTime?: () => void;
}) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const manifestRef = useRef<ManifestData | null>(null);
  const subKeyMetaRef = useRef<Map<string, { label: string; muscleSlug: string }>>(new Map());
  const meshSubKeysRef = useRef<Map<THREE.Object3D, { subKey: string; label: string; muscleSlug: string }>>(new Map());
  const subKeyMatsRef = useRef<Map<string, THREE.MeshStandardMaterial[]>>(new Map());
  const otherMatsRef = useRef<Array<{ name: string; mat: THREE.MeshStandardMaterial }>>([]);
  const controlsRef = useRef<OrbitControls | null>(null);
  const cameraRef = useRef<THREE.PerspectiveCamera | null>(null);
  const bboxMetricsRef = useRef<{ centerY: number; radius: number }>({ centerY: 0.9, radius: 1.4 });
  const cameraAnimRef = useRef<{
    active: boolean;
    fromPos: THREE.Vector3;
    toPos: THREE.Vector3;
    fromTarget: THREE.Vector3;
    toTarget: THREE.Vector3;
    t: number;
  } | null>(null);
  const onSelectRef = useRef(onSelectMuscle);
  onSelectRef.current = onSelectMuscle;

  const [viewPreset, setViewPreset] = useState<ViewPreset>('front');
  const [modelLoading, setModelLoading] = useState(true);
  const [webglFailed, setWebglFailed] = useState(false);
  const [hoveredMuscle, setHoveredMuscle] = useState<{
    subKey: string;
    label: string;
    muscleSlug: string;
  } | null>(null);

  const subScores = profile?.subMuscleScores || {};
  const parentScores = profile?.parentScores || {};
  const secondarySet = useMemo(
    () => new Set(profile?.secondarySubKeys || []),
    [profile?.secondarySubKeys],
  );
  const distBySlug = useMemo(() => {
    const map = new Map<string, AnatomyProfileDto['muscleDistribution'][number]>();
    for (const d of profile?.muscleDistribution || []) {
      map.set(d.muscleSlug, d);
    }
    return map;
  }, [profile?.muscleDistribution]);

  const hasTrainedMuscles = Object.values(parentScores).some((v) => v > 0.01);

  const applyMaterials = () => {
    const palette = getHeatPalette(themeMode);
    const hasSel = Boolean(selectedSubKey);

    for (const [subKey, mats] of subKeyMatsRef.current.entries()) {
      const score = subScores[subKey] || 0;
      const isSecondary = secondarySet.has(subKey) && score > 0;
      const isSelected = selectedSubKey === subKey;

      let baseCol: THREE.Color;
      let emissiveCol = new THREE.Color(0x000000);
      let emissiveIntensity = 0;

      if (subKey === 'context_muscle') {
        baseCol = palette.context.clone().multiplyScalar(hasSel ? 0.74 : 0.94);
      } else if (score > 0.01) {
        const heat = scoreToHeatColor(score, isSecondary, themeMode);
        const factor = isSelected ? 1.04 : hasSel ? 0.62 : 1.0;
        baseCol = heat.clone().multiplyScalar(factor);
        emissiveCol = heat.clone();
        emissiveIntensity = isSelected
          ? 0.14
          : hasSel
          ? score * 0.025
          : score * 0.055;
      } else if (isSelected) {
        baseCol = palette.inactive.clone().lerp(palette.low, 0.42);
        emissiveCol = palette.mid.clone();
        emissiveIntensity = 0.09;
      } else {
        baseCol = palette.inactive.clone().multiplyScalar(hasSel ? 0.72 : 1.0);
      }

      for (const m of mats) {
        m.color.copy(baseCol);
        m.emissive.copy(emissiveCol);
        m.emissiveIntensity = emissiveIntensity;
        m.needsUpdate = true;
      }
    }

    for (const { name, mat } of otherMatsRef.current) {
      const mult = hasSel ? 0.85 : 1.0;
      if (name === 'shorts_mat_base' || name === 'bra_mat_base' || name === 'hair_mat_charcoal') {
        mat.color.copy(palette.shorts).multiplyScalar(mult);
        mat.emissive.setHex(0x000000);
        mat.emissiveIntensity = 0;
      } else if (name === 'bra_mat_chest') {
        const sc = Math.max(subScores.chest_mid || 0, subScores.chest_upper || 0, subScores.chest_lower || 0);
        if (sc > 0.01) {
          const heat = scoreToHeatColor(sc, false, themeMode);
          mat.color.copy(palette.shorts).lerp(heat, 0.36);
          mat.emissive.copy(heat);
          mat.emissiveIntensity = 0.1 * sc;
        } else {
          mat.color.copy(palette.shorts).multiplyScalar(mult);
          mat.emissiveIntensity = 0;
        }
      } else if (name === 'shorts_mat_glutes') {
        const sc = Math.max(subScores.gluteus_maximus || 0, subScores.gluteus_medius || 0);
        if (sc > 0.01) {
          const heat = scoreToHeatColor(sc, false, themeMode);
          mat.color.copy(palette.shorts).lerp(heat, 0.36);
          mat.emissive.copy(heat);
          mat.emissiveIntensity = 0.1 * sc;
        } else {
          mat.color.copy(palette.shorts).multiplyScalar(mult);
          mat.emissiveIntensity = 0;
        }
      } else if (name.includes('bone')) {
        mat.color.copy(palette.bone).multiplyScalar(mult);
      } else {
        mat.color.copy(palette.context).multiplyScalar(mult);
      }
      mat.needsUpdate = true;
    }
  };

  useEffect(() => {
    const container = hostRef.current;
    if (!container) return;

    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, powerPreference: 'high-performance' });
    } catch {
      setWebglFailed(true);
      setModelLoading(false);
      return;
    }

    setWebglFailed(false);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = themeMode === 'light' ? 1.05 : 1.14;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;

    const width = Math.max(container.clientWidth, 320);
    const height = Math.max(container.clientHeight, 440);
    renderer.setSize(width, height);
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';
    container.innerHTML = '';
    container.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    const pmrem = new THREE.PMREMGenerator(renderer);
    const envTarget = pmrem.fromScene(new RoomEnvironment(), 0.04);
    scene.environment = envTarget.texture;
    const camera = new THREE.PerspectiveCamera(34, width / height, 0.05, 50);
    cameraRef.current = camera;

    const controls = new OrbitControls(camera, renderer.domElement);
    controls.enableDamping = true;
    controls.dampingFactor = 0.07;
    controls.enablePan = true;
    controls.screenSpacePanning = true;
    controls.minDistance = 0.45;
    controls.maxDistance = 5.2;
    controls.maxPolarAngle = Math.PI * 0.92;
    controls.minPolarAngle = Math.PI * 0.08;
    controlsRef.current = controls;

    // Studio anatomical lighting with sculptural silhouette contrast
    const hemi = new THREE.HemisphereLight(0xfff7ed, 0x2c2424, themeMode === 'light' ? 0.95 : 0.7);
    scene.add(hemi);
    const keyLight = new THREE.DirectionalLight(0xfff1e6, 2.05);
    keyLight.position.set(2.4, 3.8, 3.6);
    keyLight.castShadow = true;
    keyLight.shadow.mapSize.set(1024, 1024);
    scene.add(keyLight);
    const fillLight = new THREE.DirectionalLight(0xdbeafe, 0.95);
    fillLight.position.set(-2.6, 2.2, 2.6);
    scene.add(fillLight);
    const rimLight = new THREE.DirectionalLight(0x7dd3fc, 1.45);
    rimLight.position.set(0, 2.6, -3.8);
    scene.add(rimLight);

    let rootGroup: THREE.Object3D | null = null;
    let disposed = false;
    let pointerDownPos = { x: 0, y: 0 };
    const raycaster = new THREE.Raycaster();
    const pointer = new THREE.Vector2();

    const loadAssets = async () => {
      setModelLoading(true);
      try {
        if (!manifestRef.current) {
          const mfRes = await fetch('/anatomy/anatomy_manifest.json');
          if (mfRes.ok) {
            const mf = (await mfRes.json()) as ManifestData;
            manifestRef.current = mf;
            const metaMap = new Map<string, { label: string; muscleSlug: string }>();
            for (const reg of mf.regions) {
              if (!metaMap.has(reg.subKey)) {
                metaMap.set(reg.subKey, { label: reg.label, muscleSlug: reg.muscleSlug });
              }
            }
            subKeyMetaRef.current = metaMap;
          }
        }

        const loader = new GLTFLoader();
        const glbPath = bodyModel === 'female' ? '/anatomy/female.glb' : '/anatomy/male.glb';
        const gltf = await loader.loadAsync(glbPath);
        if (disposed) return;

        rootGroup = gltf.scene;
        subKeyMatsRef.current.clear();
        otherMatsRef.current = [];
        meshSubKeysRef.current.clear();

        const nodeToRegion = new Map<string, ManifestRegion>();
        for (const r of manifestRef.current?.regions || []) {
          nodeToRegion.set(r.nodeName, r);
        }

        rootGroup.traverse((obj) => {
          if (!(obj instanceof THREE.Mesh)) return;
          if (!obj.geometry.attributes.normal) {
            obj.geometry.computeVertexNormals();
          }
          obj.castShadow = true;
          obj.receiveShadow = true;
          const reg = nodeToRegion.get(obj.name);
          const origMats = Array.isArray(obj.material) ? obj.material : [obj.material];
          const clonedMats: THREE.MeshPhysicalMaterial[] = [];

          for (const om of origMats) {
            const mName = String(om?.name || '');
            const srcMat = om as THREE.MeshStandardMaterial | undefined;
            const std = new THREE.MeshPhysicalMaterial({
              name: mName,
              color: 0x635554,
              map: srcMat?.map || null,
              normalMap: srcMat?.normalMap || null,
              normalScale: srcMat?.normalScale ? srcMat.normalScale.clone() : new THREE.Vector2(1.15, 1.15),
              roughnessMap: srcMat?.roughnessMap || null,
              aoMap: srcMat?.aoMap || null,
              aoMapIntensity: srcMat?.aoMapIntensity ?? 1.0,
              bumpMap: srcMat?.bumpMap || null,
              roughness: 0.46,
              metalness: 0.04,
              clearcoat: 0.14,
              clearcoatRoughness: 0.5,
              envMapIntensity: 0.85,
            });
            clonedMats.push(std);

            if (mName.startsWith('muscle_mat_')) {
              const sk = mName.replace('muscle_mat_', '');
              const list = subKeyMatsRef.current.get(sk) || [];
              list.push(std);
              subKeyMatsRef.current.set(sk, list);
              if (reg) {
                meshSubKeysRef.current.set(obj, {
                  subKey: sk,
                  label: reg.label,
                  muscleSlug: reg.muscleSlug,
                });
              } else {
                const known = subKeyMetaRef.current.get(sk);
                meshSubKeysRef.current.set(obj, {
                  subKey: sk,
                  label: known?.label || sk.replace(/_/g, ' '),
                  muscleSlug: known?.muscleSlug || sk,
                });
              }
            } else {
              otherMatsRef.current.push({ name: mName, mat: std });
              if (reg) {
                meshSubKeysRef.current.set(obj, {
                  subKey: reg.subKey,
                  label: reg.label,
                  muscleSlug: reg.muscleSlug,
                });
              }
            }
          }
          obj.material = Array.isArray(obj.material) ? clonedMats : clonedMats[0];
        });

        const box = new THREE.Box3().setFromObject(rootGroup);
        const center = new THREE.Vector3();
        const size = new THREE.Vector3();
        box.getCenter(center);
        box.getSize(size);
        const radius = Math.max(size.length() * 0.5, 0.9);
        bboxMetricsRef.current = { centerY: center.y, radius };

        controls.target.set(center.x, center.y, center.z);
        const preset = CAMERA_PRESETS.front;
        const dist = radius * 2.55;
        camera.position.set(
          center.x + preset[0] * dist,
          center.y + preset[1] * dist,
          center.z + preset[2] * dist,
        );
        controls.update();

        scene.add(rootGroup);
        applyMaterials();
        setModelLoading(false);
      } catch {
        if (!disposed) {
          setWebglFailed(true);
          setModelLoading(false);
        }
      }
    };
    void loadAssets();

    const pickRegionAt = (clientX: number, clientY: number) => {
      if (!rootGroup) return null;
      const rect = renderer.domElement.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return null;
      pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
      pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;
      raycaster.setFromCamera(pointer, camera);
      const hits = raycaster.intersectObject(rootGroup, true);
      for (const hit of hits) {
        const info = meshSubKeysRef.current.get(hit.object);
        if (info && info.subKey !== 'context_muscle') {
          return info;
        }
      }
      return null;
    };

    const onPointerDown = (e: PointerEvent) => {
      pointerDownPos = { x: e.clientX, y: e.clientY };
    };
    const onPointerMove = (e: PointerEvent) => {
      const info = pickRegionAt(e.clientX, e.clientY);
      renderer.domElement.style.cursor = info ? 'pointer' : 'grab';
      setHoveredMuscle((prev) => {
        if (prev?.subKey === info?.subKey) return prev;
        return info;
      });
    };
    const onPointerLeave = () => {
      setHoveredMuscle(null);
    };
    const onPointerUp = (e: PointerEvent) => {
      const dx = e.clientX - pointerDownPos.x;
      const dy = e.clientY - pointerDownPos.y;
      if (Math.hypot(dx, dy) > 6) return;
      const info = pickRegionAt(e.clientX, e.clientY);
      if (info) {
        onSelectRef.current?.(info.subKey, info.label, info.muscleSlug);
      } else {
        onSelectRef.current?.(null);
      }
    };

    renderer.domElement.addEventListener('pointerdown', onPointerDown);
    renderer.domElement.addEventListener('pointermove', onPointerMove);
    renderer.domElement.addEventListener('pointerleave', onPointerLeave);
    renderer.domElement.addEventListener('pointerup', onPointerUp);

    const resizeObserver = new ResizeObserver(() => {
      if (!hostRef.current) return;
      const w = Math.max(hostRef.current.clientWidth, 1);
      const h = Math.max(hostRef.current.clientHeight, 1);
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
      renderer.setSize(w, h);
    });
    resizeObserver.observe(container);

    let rafId = 0;
    const renderLoop = () => {
      if (disposed) return;
      rafId = window.requestAnimationFrame(renderLoop);
      if (document.hidden) return;
      const anim = cameraAnimRef.current;
      if (anim && anim.active) {
        anim.t = Math.min(1, anim.t + 0.08);
        const ease = 1 - Math.pow(1 - anim.t, 3);
        camera.position.lerpVectors(anim.fromPos, anim.toPos, ease);
        controls.target.lerpVectors(anim.fromTarget, anim.toTarget, ease);
        if (anim.t >= 1) anim.active = false;
      }
      controls.update();
      renderer.render(scene, camera);
    };
    renderLoop();

    return () => {
      disposed = true;
      window.cancelAnimationFrame(rafId);
      renderer.domElement.removeEventListener('pointerdown', onPointerDown);
      renderer.domElement.removeEventListener('pointermove', onPointerMove);
      renderer.domElement.removeEventListener('pointerleave', onPointerLeave);
      renderer.domElement.removeEventListener('pointerup', onPointerUp);
      resizeObserver.disconnect();
      controls.dispose();
      envTarget.dispose();
      pmrem.dispose();
      if (rootGroup) {
        rootGroup.traverse((obj) => {
          if (obj instanceof THREE.Mesh) {
            obj.geometry?.dispose();
            const ms = Array.isArray(obj.material) ? obj.material : [obj.material];
            ms.forEach((m) => m?.dispose?.());
          }
        });
      }
      renderer.dispose();
    };
  }, [bodyModel]);

  useEffect(() => {
    applyMaterials();
  }, [profile, themeMode, selectedSubKey]);

  const handlePreset = (preset: ViewPreset) => {
    setViewPreset(preset);
    const cam = cameraRef.current;
    const ctrl = controlsRef.current;
    if (!cam || !ctrl) return;
    const dir = CAMERA_PRESETS[preset];
    const { centerY, radius } = bboxMetricsRef.current;
    const dist = radius * 2.55;
    cameraAnimRef.current = {
      active: true,
      fromPos: cam.position.clone(),
      toPos: new THREE.Vector3(dir[0] * dist, centerY + dir[1] * dist, dir[2] * dist),
      fromTarget: ctrl.target.clone(),
      toTarget: new THREE.Vector3(0, centerY, 0),
      t: 0,
    };
  };

  const palette = getHeatPalette(themeMode);

  // Determine active readout for hovered OR selected muscle
  const activeInspect = useMemo(() => {
    if (hoveredMuscle) return hoveredMuscle;
    if (selectedSubKey) {
      const meta = subKeyMetaRef.current.get(selectedSubKey);
      return {
        subKey: selectedSubKey,
        label: meta?.label || selectedSubKey.replace(/_/g, ' '),
        muscleSlug: meta?.muscleSlug || selectedSubKey,
      };
    }
    return null;
  }, [hoveredMuscle, selectedSubKey]);

  const activeStats = activeInspect ? distBySlug.get(activeInspect.muscleSlug) : null;
  const activeScore = activeInspect
    ? subScores[activeInspect.subKey] || parentScores[activeInspect.muscleSlug] || 0
    : 0;
  const activeTierLabel = !activeInspect
    ? ''
    : activeScore <= 0.01
    ? 'Untrained in period'
    : secondarySet.has(activeInspect.subKey) && (subScores[activeInspect.subKey] || 0) < 0.7
    ? 'Secondary stimulus'
    : 'Primary stimulus';

  return (
    <div
      className="anatomy-stage"
      style={{
        background: `radial-gradient(circle at 50% 24%, ${palette.bgTop}, ${palette.bgBottom})`,
      }}
    >
      {webglFailed ? (
        <div className="anatomy-2d-fallback">
          <div className="anatomy-2d-figures">
            {(['front', 'back'] as const).map((side) => (
              <svg key={side} viewBox="0 0 120 220" className="anatomy-svg-body">
                <text x="60" y="14" textAnchor="middle" fontSize="9" fill="currentColor" opacity="0.6">
                  {side.toUpperCase()} VIEW
                </text>
                {/* Head + torso neutral silhouette */}
                <circle
                  cx="60"
                  cy="28"
                  r="10"
                  fill={`#${palette.inactive.getHexString()}`}
                  stroke={palette.silhouetteStroke}
                  strokeWidth="1"
                />
                <path
                  d="M42 42 L78 42 L74 112 L46 112 Z"
                  fill={`#${palette.inactive.getHexString()}`}
                  stroke={palette.silhouetteStroke}
                  strokeWidth="1"
                />
                {side === 'front' ? (
                  <>
                    <ellipse
                      cx="51"
                      cy="57"
                      rx="9"
                      ry="7"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'chest'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('chest_mid', 'Pectoralis Major', 'chest')}
                      style={{ cursor: 'pointer' }}
                    />
                    <ellipse
                      cx="69"
                      cy="57"
                      rx="9"
                      ry="7"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'chest'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('chest_mid', 'Pectoralis Major', 'chest')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="51"
                      y="68"
                      width="18"
                      height="30"
                      rx="6"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'core'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('rectus_abdominis', 'Rectus Abdominis', 'core')}
                      style={{ cursor: 'pointer' }}
                    />
                    <ellipse
                      cx="35"
                      cy="50"
                      rx="6"
                      ry="8"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'shoulders'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('anterior_deltoid', 'Deltoids', 'shoulders')}
                      style={{ cursor: 'pointer' }}
                    />
                    <ellipse
                      cx="85"
                      cy="50"
                      rx="6"
                      ry="8"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'shoulders'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('anterior_deltoid', 'Deltoids', 'shoulders')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="29"
                      y="60"
                      width="9"
                      height="24"
                      rx="4"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'biceps'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('biceps', 'Biceps', 'biceps')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="82"
                      y="60"
                      width="9"
                      height="24"
                      rx="4"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'biceps'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('biceps', 'Biceps', 'biceps')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="44"
                      y="115"
                      width="14"
                      height="44"
                      rx="6"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'quadriceps'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('quadriceps', 'Quadriceps', 'quadriceps')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="62"
                      y="115"
                      width="14"
                      height="44"
                      rx="6"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'quadriceps'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('quadriceps', 'Quadriceps', 'quadriceps')}
                      style={{ cursor: 'pointer' }}
                    />
                  </>
                ) : (
                  <>
                    <path
                      d="M44 46 L76 46 L71 84 L49 84 Z"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'back'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('lats', 'Latissimus & Traps', 'back')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="29"
                      y="60"
                      width="9"
                      height="24"
                      rx="4"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'triceps'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('triceps', 'Triceps', 'triceps')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="82"
                      y="60"
                      width="9"
                      height="24"
                      rx="4"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'triceps'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('triceps', 'Triceps', 'triceps')}
                      style={{ cursor: 'pointer' }}
                    />
                    <ellipse
                      cx="60"
                      cy="104"
                      rx="16"
                      ry="11"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'glutes'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('gluteus_maximus', 'Glutes', 'glutes')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="45"
                      y="120"
                      width="13"
                      height="40"
                      rx="5"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'hamstrings'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('hamstrings', 'Hamstrings', 'hamstrings')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="62"
                      y="120"
                      width="13"
                      height="40"
                      rx="5"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'hamstrings'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('hamstrings', 'Hamstrings', 'hamstrings')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="46"
                      y="164"
                      width="11"
                      height="34"
                      rx="4"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'calves'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('gastrocnemius', 'Calves', 'calves')}
                      style={{ cursor: 'pointer' }}
                    />
                    <rect
                      x="63"
                      y="164"
                      width="11"
                      height="34"
                      rx="4"
                      fill={`#${scoreToHeatColor(scoreForParentOrFallback(profile, 'calves'), false, themeMode).getHexString()}`}
                      onClick={() => onSelectMuscle?.('gastrocnemius', 'Calves', 'calves')}
                      style={{ cursor: 'pointer' }}
                    />
                  </>
                )}
              </svg>
            ))}
          </div>
          <div className="text-muted text-xs" style={{ marginTop: 8 }}>
            2D anatomical preview active (WebGL unavailable on this browser context)
          </div>
        </div>
      ) : (
        <div ref={hostRef} className="anatomy-canvas-host" />
      )}

      {modelLoading && !webglFailed && (
        <div className="anatomy-overlay-center">
          <div className="spinner-ring" />
          <span style={{ marginLeft: 10 }}>Loading 3D {bodyModel} anatomy...</span>
        </div>
      )}

      {!modelLoading && !hasTrainedMuscles && (
        <div className="anatomy-empty-banner">
          <div>
            <strong>{hasWorkoutDataInRange ? 'Untrained muscle view' : 'No completed workouts in range'}</strong>
            <div className="text-xs text-muted">
              {rangeEmptyHint || 'Select another date window or view All Time workouts.'}
            </div>
          </div>
          {onSwitchAllTime && (
            <button type="button" className="btn btn-secondary btn-xs" onClick={onSwitchAllTime}>
              Show Range / All
            </button>
          )}
        </div>
      )}

      {activeInspect && (
        <div className="anatomy-selection-chip">
          <div>
            <div style={{ fontWeight: 700, textTransform: 'capitalize' }}>
              {activeInspect.label}
            </div>
            <div className="text-xs" style={{ opacity: 0.85 }}>
              {activeInspect.muscleSlug.toUpperCase()} · {activeTierLabel}
              {activeStats
                ? ` · ${activeStats.completedSets} sets · ${activeStats.volumeKg.toLocaleString()} kg`
                : ''}
              {activeScore > 0.01 ? ` (${Math.round(activeScore * 100)}%)` : ''}
            </div>
          </div>
          {selectedSubKey && (
            <button
              type="button"
              onClick={() => onSelectMuscle?.(null)}
              style={{
                background: 'transparent',
                border: 'none',
                color: 'inherit',
                cursor: 'pointer',
                fontWeight: 700,
              }}
              aria-label="Clear selection"
            >
              ✕
            </button>
          )}
        </div>
      )}

      {!webglFailed && (
        <div className="anatomy-preset-bar">
          {(['front', 'back', 'left', 'right', 'reset'] as ViewPreset[]).map((p) => (
            <button
              key={p}
              type="button"
              onClick={() => handlePreset(p)}
              className={`nav-pill ${viewPreset === p ? 'active' : ''}`}
              style={{ padding: '4px 10px', fontSize: 11, textTransform: 'uppercase' }}
            >
              {p}
            </button>
          ))}
          <button
            type="button"
            onClick={() => {
              const cam = cameraRef.current;
              const ctrl = controlsRef.current;
              if (!cam || !ctrl) return;
              const offset = cam.position.clone().sub(ctrl.target);
              offset.multiplyScalar(0.8);
              if (offset.length() >= 0.55) {
                cam.position.copy(ctrl.target).add(offset);
                ctrl.update();
              }
            }}
            className="nav-pill"
            style={{ padding: '4px 9px', fontSize: 12, fontWeight: 800 }}
            title="Zoom In"
          >
            +
          </button>
          <button
            type="button"
            onClick={() => {
              const cam = cameraRef.current;
              const ctrl = controlsRef.current;
              if (!cam || !ctrl) return;
              const offset = cam.position.clone().sub(ctrl.target);
              offset.multiplyScalar(1.22);
              if (offset.length() <= 4.8) {
                cam.position.copy(ctrl.target).add(offset);
                ctrl.update();
              }
            }}
            className="nav-pill"
            style={{ padding: '4px 9px', fontSize: 12, fontWeight: 800 }}
            title="Zoom Out"
          >
            −
          </button>
        </div>
      )}
    </div>
  );
}
