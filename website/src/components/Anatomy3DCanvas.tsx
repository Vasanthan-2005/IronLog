import React, { useEffect, useMemo, useRef, useState } from 'react';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/examples/jsm/libs/meshopt_decoder.module.js';
import type { AnatomyProfileDto } from '../api';
import {
  AnatomyManifestRegion,
  fetchGlbBufferCached,
  fetchManifestCached,
} from '../utils/anatomyAssets';

export type { AnatomyManifestRegion };

export type CameraAnglePreset = 'front' | 'back' | 'left' | 'right';

export interface MuscleSelectionInfo {
  subKey: string;
  muscleSlug: string;
  label: string;
  side?: string;
  score: number;
  volumeKg: number;
  completedSets: number;
}

export interface Anatomy3DCanvasProps {
  gender: 'male' | 'female';
  profile: AnatomyProfileDto | null;
  themeMode?: 'dark' | 'light';
  selectedSubKey?: string | null;
  selectedSubKeys?: string[];
  selectedMuscleSlug?: string | null;
  cameraPreset?: CameraAnglePreset;
  onCameraPresetChange?: (preset: CameraAnglePreset) => void;
  onSelectMuscle?: (muscle: MuscleSelectionInfo | null, opts?: { multiKey?: boolean }) => void;
  onToggleFullscreen?: () => void;
  onCaptureCloseup?: (dataUrl: string | null) => void;
  compactHud?: boolean;
  showAngleBar?: boolean;
  showRotationBadge?: boolean;
  height?: number | string;
}

function clamp01(v: number): number {
  return Math.max(0, Math.min(1, v));
}

function scoreToHeatColor(score: number, themeMode: 'dark' | 'light'): {
  color: THREE.Color;
  emissive: THREE.Color;
  emissiveIntensity: number;
} {
  // Neutral stone-slate sculpted finish matching normal anatomical model appearance
  const baseSlate =
    themeMode === 'dark'
      ? new THREE.Color('#988682')
      : new THREE.Color('#887a77');

  if (score <= 0.01) {
    return {
      color: baseSlate,
      emissive: new THREE.Color('#000000'),
      emissiveIntensity: 0,
    };
  }

  // Light activation: soft yellow/amber -> moderate: orange -> high: coral red
  const t = clamp01(score);
  const lowColor = new THREE.Color('#fcd34d');
  const midColor = new THREE.Color('#fb923c');
  const highColor = new THREE.Color('#ef4444');
  const heatColor =
    t < 0.38
      ? lowColor.clone().lerp(midColor, t / 0.38)
      : midColor.clone().lerp(highColor, (t - 0.38) / 0.62);

  return {
    color: baseSlate.clone().lerp(heatColor, 0.32 + t * 0.58),
    emissive: heatColor.clone(),
    emissiveIntensity: 0.08 + t * 0.22,
  };
}

function presetToVector(preset: CameraAnglePreset): THREE.Vector3 {
  const dist = 2.75;
  const y = 1.02;
  switch (preset) {
    case 'back':
      return new THREE.Vector3(0, y, -dist);
    case 'left':
      return new THREE.Vector3(-dist, y, 0);
    case 'right':
      return new THREE.Vector3(dist, y, 0);
    case 'front':
    default:
      return new THREE.Vector3(0, y, dist);
  }
}

function Anatomy3DCanvasInner({
  gender,
  profile,
  themeMode = 'dark',
  selectedSubKey = null,
  selectedSubKeys,
  selectedMuscleSlug = null,
  cameraPreset,
  onCameraPresetChange,
  onSelectMuscle,
  onToggleFullscreen,
  onCaptureCloseup,
  compactHud = false,
  showAngleBar = true,
  showRotationBadge = false,
  height = 520,
}: Anatomy3DCanvasProps) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const [internalPreset, setInternalPreset] = useState<CameraAnglePreset>('front');
  const activePreset = cameraPreset ?? internalPreset;

  const [hoveredInfo, setHoveredInfo] = useState<MuscleSelectionInfo | null>(null);
  const [loading, setLoading] = useState<boolean>(true);
  const [webglError, setWebglError] = useState<string | null>(null);
  const [zoomInteractive, setZoomInteractive] = useState<boolean>(true);

  const onSelectRef = useRef(onSelectMuscle);
  onSelectRef.current = onSelectMuscle;
  const onCaptureRef = useRef(onCaptureCloseup);
  onCaptureRef.current = onCaptureCloseup;
  const onPresetChangeRef = useRef(onCameraPresetChange);
  onPresetChangeRef.current = onCameraPresetChange;

  const effectiveSelectedSubKeys = useMemo(() => {
    const out = new Set<string>();
    if (selectedSubKey) out.add(selectedSubKey);
    for (const k of selectedSubKeys || []) {
      if (k) out.add(k);
    }
    return out;
  }, [selectedSubKey, selectedSubKeys]);

  const { distBySlug, slugScores, subScores } = useMemo(() => {
    const map = new Map<string, AnatomyProfileDto['muscleDistribution'][number]>();
    let maxV = 0;
    for (const item of profile?.muscleDistribution || []) {
      map.set(item.muscleSlug, item);
      if ((item.volumeKg || 0) > maxV) maxV = item.volumeKg;
    }

    const scores = new Map<string, number>();
    for (const [slug, item] of map.entries()) {
      const vol = Number(item.volumeKg) || 0;
      if (vol > 0 && maxV > 0) {
        scores.set(slug, clamp01(vol / maxV));
      } else if ((item.intensity || 0) > 0) {
        scores.set(slug, clamp01(item.intensity));
      }
    }

    const sScores = new Map<string, number>();
    for (const [k, v] of Object.entries(profile?.subMuscleScores || {})) {
      if ((Number(v) || 0) > 0) sScores.set(k, clamp01(Number(v) || 0));
    }

    return { distBySlug: map, slugScores: scores, subScores: sScores };
  }, [profile]);

  const dataRef = useRef({
    distBySlug,
    slugScores,
    subScores,
    themeMode,
    effectiveSelectedSubKeys,
    selectedMuscleSlug,
  });
  dataRef.current = {
    distBySlug,
    slugScores,
    subScores,
    themeMode,
    effectiveSelectedSubKeys,
    selectedMuscleSlug,
  };

  const controlsApiRef = useRef<{
    setCameraPreset: (p: CameraAnglePreset) => void;
    zoomStep: (factor: number) => void;
    resetView: () => void;
    focusSelection: (subKeys: Set<string>, slug: string | null) => void;
    refreshMaterials: () => void;
    captureCloseupFor: (subKeys: Set<string>, slug: string | null) => void;
    setZoomEnabled: (enabled: boolean) => void;
  } | null>(null);

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;

    let disposed = false;
    let rafId = 0;
    let renderer: THREE.WebGLRenderer | null = null;
    let scene: THREE.Scene | null = null;
    let camera: THREE.PerspectiveCamera | null = null;
    let controls: OrbitControls | null = null;
    let resizeObs: ResizeObserver | null = null;
    let rootRig: THREE.Object3D | null = null;

    const regionMeshMap = new Map<
      THREE.Mesh,
      {
        region: AnatomyManifestRegion;
        mat: THREE.MeshStandardMaterial;
      }
    >();
    const regionByNode = new Map<string, AnatomyManifestRegion>();
    const regionByMat = new Map<string, AnatomyManifestRegion>();
    const regionBySubKey = new Map<string, AnatomyManifestRegion>();
    const regionBySlug = new Map<string, AnatomyManifestRegion>();
    const allRegionsBySubKey = new Map<string, AnatomyManifestRegion[]>();
    let hoveredMesh: THREE.Mesh | null = null;

    let rigScale = 1;
    const rigOffset = new THREE.Vector3();
    let lerpActive = false;
    const defaultTarget = new THREE.Vector3(0, 0.96, 0);
    const desiredCamPos = presetToVector(activePreset);
    const desiredTarget = defaultTarget.clone();

    const requestRender = () => {
      if (disposed || rafId !== 0 || !renderer || !scene || !camera || !controls) return;
      rafId = window.requestAnimationFrame(() => {
        rafId = 0;
        if (disposed || !renderer || !scene || !camera || !controls) return;

        let needsMoreFrames = false;
        if (lerpActive) {
          camera.position.lerp(desiredCamPos, 0.16);
          controls.target.lerp(desiredTarget, 0.16);
          if (
            camera.position.distanceTo(desiredCamPos) < 0.004 &&
            controls.target.distanceTo(desiredTarget) < 0.004
          ) {
            camera.position.copy(desiredCamPos);
            controls.target.copy(desiredTarget);
            lerpActive = false;
          } else {
            needsMoreFrames = true;
          }
        }

        const dampingUpdated = controls.update();
        renderer.render(scene, camera);

        if (needsMoreFrames || dampingUpdated) {
          requestRender();
        }
      });
    };

    try {
      const width = Math.max(240, host.clientWidth || 460);
      const heightPx = Math.max(300, host.clientHeight || 540);

      scene = new THREE.Scene();

      camera = new THREE.PerspectiveCamera(34, width / heightPx, 0.1, 40);
      camera.position.copy(desiredCamPos);

      renderer = new THREE.WebGLRenderer({
        antialias: true,
        alpha: true,
        powerPreference: 'high-performance',
      });
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
      renderer.setSize(width, heightPx);
      renderer.shadowMap.enabled = false;
      renderer.toneMapping = THREE.ACESFilmicToneMapping;
      renderer.toneMappingExposure = 1.1;
      renderer.domElement.style.display = 'block';
      renderer.domElement.style.width = '100%';
      renderer.domElement.style.height = '100%';
      renderer.domElement.style.cursor = 'grab';

      host.innerHTML = '';
      host.appendChild(renderer.domElement);

      controls = new OrbitControls(camera, renderer.domElement);
      controls.target.copy(defaultTarget);
      controls.enableDamping = true;
      controls.dampingFactor = 0.09;
      controls.enablePan = false;
      controls.enableZoom = zoomInteractive;
      controls.minDistance = 0.95;
      controls.maxDistance = 4.6;
      controls.minPolarAngle = 0.25;
      controls.maxPolarAngle = Math.PI - 0.2;
      controls.addEventListener('change', requestRender);

      // Sculptural anatomical lighting with violet & electric blue rim separation
      const hemi = new THREE.HemisphereLight('#dbeafe', '#090d1f', 1.2);
      scene.add(hemi);

      const frontKey = new THREE.DirectionalLight('#fff7ed', 1.8);
      frontKey.position.set(2.2, 3.2, 3.4);
      scene.add(frontKey);

      const backKey = new THREE.DirectionalLight('#e2e8f0', 1.35);
      backKey.position.set(-1.5, 2.5, -3.4);
      scene.add(backKey);

      const violetRim = new THREE.DirectionalLight('#8b5cf6', 1.45);
      violetRim.position.set(-3.0, 1.6, -1.0);
      scene.add(violetRim);

      const blueRim = new THREE.DirectionalLight('#3b82f6', 1.25);
      blueRim.position.set(3.0, 1.4, -1.2);
      scene.add(blueRim);

      // Floor neon holographic projection rings (static meshes -> zero idle CPU cost)
      const ringGeoOuter = new THREE.RingGeometry(0.49, 0.52, 64);
      const ringMatOuter = new THREE.MeshBasicMaterial({
        color: '#6366f1',
        side: THREE.DoubleSide,
        transparent: true,
        opacity: 0.65,
      });
      const ringOuter = new THREE.Mesh(ringGeoOuter, ringMatOuter);
      ringOuter.rotation.x = -Math.PI / 2;
      ringOuter.position.y = 0.004;
      scene.add(ringOuter);

      const ringGeoInner = new THREE.RingGeometry(0.32, 0.34, 48);
      const ringMatInner = new THREE.MeshBasicMaterial({
        color: '#38bdf8',
        side: THREE.DoubleSide,
        transparent: true,
        opacity: 0.52,
      });
      const ringInner = new THREE.Mesh(ringGeoInner, ringMatInner);
      ringInner.rotation.x = -Math.PI / 2;
      ringInner.position.y = 0.006;
      scene.add(ringInner);

      const resolveRegionForHit = (
        region: AnatomyManifestRegion,
        selSet: Set<string>,
        selSlug: string | null,
      ): boolean => {
        if (selSet.size > 0) return selSet.has(region.subKey);
        if (selSlug) return region.muscleSlug === selSlug;
        return false;
      };

      const applyMaterialColors = () => {
        const {
          slugScores: sMap,
          subScores: sbMap,
          themeMode: tm,
          effectiveSelectedSubKeys: selSet,
          selectedMuscleSlug: selSlug,
        } = dataRef.current;

        for (const [mesh, meta] of regionMeshMap.entries()) {
          const slug = meta.region.muscleSlug;
          const score = sbMap.get(meta.region.subKey) ?? sMap.get(slug) ?? 0;
          const heat = scoreToHeatColor(score, tm);
          const isSelected = resolveRegionForHit(meta.region, selSet, selSlug);
          const isHovered = mesh === hoveredMesh;

          if (isSelected) {
            meta.mat.color.set('#fb923c');
            meta.mat.emissive.set('#ff7a00');
            meta.mat.emissiveIntensity = 0.62;
            meta.mat.roughness = 0.38;
          } else if (isHovered) {
            meta.mat.color.copy(heat.color).lerp(new THREE.Color('#c4b5fd'), 0.28);
            meta.mat.emissive.set('#8b5cf6');
            meta.mat.emissiveIntensity = 0.24;
            meta.mat.roughness = 0.42;
          } else {
            meta.mat.color.copy(heat.color);
            meta.mat.emissive.copy(heat.emissive);
            meta.mat.emissiveIntensity = heat.emissiveIntensity;
            meta.mat.roughness = 0.62;
          }
        }
        requestRender();
      };

      const startCameraTween = (pos: THREE.Vector3, target: THREE.Vector3) => {
        desiredCamPos.copy(pos);
        desiredTarget.copy(target);
        lerpActive = true;
        requestRender();
      };

      const computeRegionFocusCenter = (
        subKeys: Set<string>,
        slug: string | null,
      ): { target: THREE.Vector3; dir: THREE.Vector3 } | null => {
        const matched: AnatomyManifestRegion[] = [];
        for (const k of subKeys) {
          for (const r of allRegionsBySubKey.get(k) || []) {
            if (r.focusTarget) matched.push(r);
          }
        }
        if (matched.length === 0 && slug) {
          const single = regionBySlug.get(slug);
          if (single?.focusTarget) matched.push(single);
        }
        if (matched.length === 0) return null;

        // Bilateral groups (e.g. Left + Right Chest) average X cleanly to 0 for symmetric close-up framing!
        const sumTarget = new THREE.Vector3();
        const sumDir = new THREE.Vector3();
        for (const r of matched) {
          sumTarget.add(new THREE.Vector3(...(r.focusTarget || [0, 1.0, 0])));
          sumDir.add(new THREE.Vector3(...(r.focusDir || [0, 0.06, 1])));
        }
        sumTarget.divideScalar(matched.length).multiplyScalar(rigScale).add(rigOffset);
        if (sumDir.lengthSq() < 0.01) sumDir.set(0, 0.06, 1);
        sumDir.normalize();
        // Force nearly straight-on X for bilateral symmetric pairs
        if (matched.length >= 2) {
          sumDir.x = 0;
          sumDir.normalize();
        }
        return { target: sumTarget, dir: sumDir };
      };

      const captureCloseupFor = (subKeys: Set<string>, slug: string | null) => {
        if (!renderer || !scene || !camera || !rootRig || !onCaptureRef.current) return;
        const focus = computeRegionFocusCenter(subKeys, slug);
        if (!focus) return;

        try {
          const glCanvas = renderer.domElement;
          const cw = glCanvas.width;
          const ch = glCanvas.height;
          if (cw < 160 || ch < 160) return;

          const snapSize = Math.min(200, cw, ch);
          const closeupCam = new THREE.PerspectiveCamera(30, 1, 0.05, 12);
          closeupCam.position.copy(focus.target).add(focus.dir.clone().multiplyScalar(0.72));
          closeupCam.lookAt(focus.target);

          // Render off-compositor square close-up frame inside tiny top-left scissor then restore full frame
          renderer.setScissorTest(true);
          const dpr = renderer.getPixelRatio() || 1;
          const cssW = Math.max(1, glCanvas.clientWidth || Math.round(cw / dpr));
          const cssH = Math.max(1, glCanvas.clientHeight || Math.round(ch / dpr));
          // Three.js multiplies viewport/scissor args by dpr internally, so pass CSS pixels
          const snapCss = Math.min(cssW, cssH, Math.max(120, Math.round(snapSize / dpr)));
          const snapPx = Math.min(cw, ch, Math.round(snapCss * dpr));

          renderer.setViewport(0, cssH - snapCss, snapCss, snapCss);
          renderer.setScissor(0, cssH - snapCss, snapCss, snapCss);
          renderer.clear();
          renderer.render(scene, closeupCam);

          const outCanvas = document.createElement('canvas');
          outCanvas.width = 180;
          outCanvas.height = 180;
          const ctx = outCanvas.getContext('2d');
          if (ctx) {
            ctx.fillStyle = '#080d22';
            ctx.fillRect(0, 0, 180, 180);
            ctx.drawImage(glCanvas, 0, 0, snapPx, snapPx, 0, 0, 180, 180);
            onCaptureRef.current(outCanvas.toDataURL('image/jpeg', 0.88));
          }

          renderer.setScissorTest(false);
          renderer.setViewport(0, 0, cssW, cssH);
          renderer.render(scene, camera);
        } catch {
          try {
            renderer.setScissorTest(false);
            if (renderer.domElement.clientWidth > 0 && renderer.domElement.clientHeight > 0) {
              renderer.setViewport(0, 0, renderer.domElement.clientWidth, renderer.domElement.clientHeight);
              renderer.render(scene, camera);
            }
          } catch {
            // ignore cleanup failures
          }
        }
      };

      controlsApiRef.current = {
        setCameraPreset: (p: CameraAnglePreset) => {
          if (cameraPreset === undefined) setInternalPreset(p);
          onPresetChangeRef.current?.(p);
          startCameraTween(presetToVector(p), defaultTarget);
        },
        zoomStep: (factor: number) => {
          if (!camera || !controls) return;
          const offset = camera.position.clone().sub(controls.target);
          const nextDist = Math.max(
            controls.minDistance,
            Math.min(controls.maxDistance, offset.length() * factor),
          );
          offset.setLength(nextDist);
          startCameraTween(controls.target.clone().add(offset), controls.target.clone());
        },
        resetView: () => {
          if (cameraPreset === undefined) setInternalPreset('front');
          onPresetChangeRef.current?.('front');
          onSelectRef.current?.(null);
          startCameraTween(presetToVector('front'), defaultTarget);
        },
        focusSelection: (subKeys: Set<string>, slug: string | null) => {
          const focus = computeRegionFocusCenter(subKeys, slug);
          if (!focus) return;
          const camPos = focus.target.clone().add(focus.dir.clone().multiplyScalar(1.68));
          startCameraTween(camPos, focus.target);
        },
        refreshMaterials: applyMaterialColors,
        captureCloseupFor,
        setZoomEnabled: (enabled: boolean) => {
          if (controls) controls.enableZoom = enabled;
        },
      };

      const raycaster = new THREE.Raycaster();
      const pointer = new THREE.Vector2();
      let pointerDownXY = { x: 0, y: 0 };

      const findHitRegion = (clientX: number, clientY: number) => {
        if (!renderer || !camera || regionMeshMap.size === 0) return null;
        const rect = renderer.domElement.getBoundingClientRect();
        pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
        pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;
        raycaster.setFromCamera(pointer, camera);
        const meshes = Array.from(regionMeshMap.keys());
        const hits = raycaster.intersectObjects(meshes, false);
        if (hits.length === 0) return null;
        const mesh = hits[0].object as THREE.Mesh;
        const meta = regionMeshMap.get(mesh);
        return meta ? { mesh, meta } : null;
      };

      const toSelectionInfo = (region: AnatomyManifestRegion): MuscleSelectionInfo => {
        const dist = dataRef.current.distBySlug.get(region.muscleSlug);
        const score =
          dataRef.current.subScores.get(region.subKey) ??
          dataRef.current.slugScores.get(region.muscleSlug) ??
          0;
        return {
          subKey: region.subKey,
          muscleSlug: region.muscleSlug,
          label: region.label,
          side: region.side,
          score,
          volumeKg: Math.round(dist?.volumeKg || 0),
          completedSets: dist?.completedSets || 0,
        };
      };

      const handlePointerMove = (ev: PointerEvent) => {
        const hit = findHitRegion(ev.clientX, ev.clientY);
        const nextHover = hit ? hit.mesh : null;
        if (nextHover !== hoveredMesh) {
          hoveredMesh = nextHover;
          if (renderer) renderer.domElement.style.cursor = nextHover ? 'pointer' : 'grab';
          setHoveredInfo(hit ? toSelectionInfo(hit.meta.region) : null);
          applyMaterialColors();
        }
      };

      const handlePointerDown = (ev: PointerEvent) => {
        pointerDownXY = { x: ev.clientX, y: ev.clientY };
        if (renderer) renderer.domElement.style.cursor = 'grabbing';
      };

      const handlePointerUp = (ev: PointerEvent) => {
        if (renderer) renderer.domElement.style.cursor = hoveredMesh ? 'pointer' : 'grab';
        const dist = Math.hypot(ev.clientX - pointerDownXY.x, ev.clientY - pointerDownXY.y);
        if (dist > 6) return;
        const hit = findHitRegion(ev.clientX, ev.clientY);
        if (hit) {
          onSelectRef.current?.(toSelectionInfo(hit.meta.region), {
            multiKey: ev.ctrlKey || ev.metaKey || ev.shiftKey,
          });
        } else {
          onSelectRef.current?.(null);
        }
      };

      renderer.domElement.addEventListener('pointermove', handlePointerMove);
      renderer.domElement.addEventListener('pointerdown', handlePointerDown);
      renderer.domElement.addEventListener('pointerup', handlePointerUp);

      resizeObs = new ResizeObserver((entries) => {
        if (disposed || !renderer || !camera) return;
        for (const entry of entries) {
          const w = Math.max(240, Math.floor(entry.contentRect.width));
          const h = Math.max(300, Math.floor(entry.contentRect.height));
          camera.aspect = w / h;
          camera.updateProjectionMatrix();
          renderer.setSize(w, h);
          requestRender();
        }
      });
      resizeObs.observe(host);

      const rigUrl = gender === 'female' ? '/anatomy/female.glb' : '/anatomy/male.glb';
      setLoading(true);
      setWebglError(null);

      Promise.all([fetchManifestCached(), fetchGlbBufferCached(rigUrl), MeshoptDecoder.ready])
        .then(([manifest, buffer]) => {
          if (disposed || !scene || !camera || !controls) return;
          const loader = new GLTFLoader();
          loader.setMeshoptDecoder(
            MeshoptDecoder as unknown as Parameters<GLTFLoader['setMeshoptDecoder']>[0],
          );

          loader.parse(
            buffer.slice(0),
            '',
            (gltf) => {
              if (disposed || !scene || !camera || !controls) return;
              rootRig = gltf.scene;

              const box = new THREE.Box3().setFromObject(rootRig);
              const size = box.getSize(new THREE.Vector3());
              const center = box.getCenter(new THREE.Vector3());
              const targetHeight = 1.92;
              rigScale = size.y > 0.01 ? targetHeight / size.y : 1;
              rigOffset.set(
                -center.x * rigScale,
                -box.min.y * rigScale + 0.01,
                -center.z * rigScale,
              );
              rootRig.scale.setScalar(rigScale);
              rootRig.position.copy(rigOffset);

              for (const reg of manifest?.regions || []) {
                regionByNode.set(reg.nodeName, reg);
                if (reg.materialName && !regionByMat.has(reg.materialName)) {
                  regionByMat.set(reg.materialName, reg);
                }
                if (!regionBySubKey.has(reg.subKey)) regionBySubKey.set(reg.subKey, reg);
                if (!regionBySlug.has(reg.muscleSlug)) regionBySlug.set(reg.muscleSlug, reg);
                const bucket = allRegionsBySubKey.get(reg.subKey) || [];
                bucket.push(reg);
                allRegionsBySubKey.set(reg.subKey, bucket);
              }

              rootRig.traverse((obj) => {
                if (!(obj instanceof THREE.Mesh)) return;
                const origMatName = Array.isArray(obj.material)
                  ? obj.material[0]?.name || ''
                  : obj.material?.name || '';
                const region =
                  regionByNode.get(obj.name) ||
                  regionByNode.get(obj.parent?.name || '') ||
                  regionByMat.get(origMatName);
                if (region) {
                  const mat = new THREE.MeshStandardMaterial({
                    color: '#988682',
                    roughness: 0.62,
                    metalness: 0.06,
                  });
                  if (Array.isArray(obj.material)) {
                    obj.material.forEach((m) => m.dispose());
                  } else if (obj.material) {
                    obj.material.dispose();
                  }
                  obj.material = mat;
                  regionMeshMap.set(obj, { region, mat });
                } else {
                  const lowerMat = origMatName.toLowerCase();
                  const lowerNode = obj.name.toLowerCase();
                  let ctxColor = '#887875';
                  let ctxRoughness = 0.68;
                  if (
                    lowerMat === 'shorts_mat_base' ||
                    lowerMat === 'bra_mat_base' ||
                    lowerNode.includes('shorts') ||
                    lowerNode.includes('bra')
                  ) {
                    ctxColor = '#1e2430';
                    ctxRoughness = 0.82;
                  } else if (lowerMat === 'hair_mat_charcoal' || lowerNode.includes('hair')) {
                    ctxColor = '#30343e';
                    ctxRoughness = 0.78;
                  } else if (lowerMat.includes('bone') || lowerNode.includes('bone')) {
                    ctxColor = '#bab2a8';
                    ctxRoughness = 0.58;
                  } else if (lowerMat.includes('tendon') || lowerNode.includes('tendon')) {
                    ctxColor = '#c6bcb0';
                    ctxRoughness = 0.55;
                  } else if (lowerMat.includes('cartilage') || lowerNode.includes('cartilage')) {
                    ctxColor = '#a6a098';
                    ctxRoughness = 0.6;
                  }
                  const neutralMat = new THREE.MeshStandardMaterial({
                    color: ctxColor,
                    roughness: ctxRoughness,
                    metalness: 0.04,
                  });
                  if (Array.isArray(obj.material)) {
                    obj.material.forEach((m) => m.dispose());
                  } else if (obj.material) {
                    obj.material.dispose();
                  }
                  obj.material = neutralMat;
                }
              });

              scene.add(rootRig);
              camera.position.copy(desiredCamPos);
              controls.target.copy(defaultTarget);
              controls.update();

              applyMaterialColors();
              setLoading(false);
              requestRender();
              window.setTimeout(() => {
                if (!disposed) {
                  captureCloseupFor(
                    dataRef.current.effectiveSelectedSubKeys,
                    dataRef.current.selectedMuscleSlug,
                  );
                }
              }, 60);
            },
            (parseErr) => {
              if (!disposed) {
                console.error('[Anatomy3DCanvas] Parse error:', parseErr);
                setWebglError('Unable to decode 3D anatomy asset.');
                setLoading(false);
              }
            },
          );
        })
        .catch((err) => {
          if (!disposed) {
            console.error('[Anatomy3DCanvas] Asset load error:', err);
            setWebglError('3D anatomy rig unavailable offline.');
            setLoading(false);
          }
        });

      const cleanupListeners = () => {
        renderer?.domElement.removeEventListener('pointermove', handlePointerMove);
        renderer?.domElement.removeEventListener('pointerdown', handlePointerDown);
        renderer?.domElement.removeEventListener('pointerup', handlePointerUp);
      };

      return () => {
        disposed = true;
        if (rafId) window.cancelAnimationFrame(rafId);
        resizeObs?.disconnect();
        cleanupListeners();
        controls?.dispose();
        controlsApiRef.current = null;
        if (scene) {
          scene.traverse((obj) => {
            if (obj instanceof THREE.Mesh) {
              obj.geometry?.dispose();
              if (Array.isArray(obj.material)) {
                obj.material.forEach((m) => m.dispose());
              } else {
                obj.material?.dispose();
              }
            }
          });
        }
        renderer?.dispose();
        if (host.contains(renderer?.domElement || null)) {
          host.innerHTML = '';
        }
      };
    } catch (err) {
      console.error('[Anatomy3DCanvas] WebGL unavailable:', err);
      setWebglError('WebGL hardware acceleration unavailable on this device.');
      setLoading(false);
      return () => {
        disposed = true;
      };
    }
  }, [gender]);

  // Apply dynamic material colors and regenerate close-up snapshot on selection change
  useEffect(() => {
    controlsApiRef.current?.refreshMaterials();
    if (effectiveSelectedSubKeys.size === 0 && !selectedMuscleSlug) {
      onCaptureRef.current?.(null);
      return;
    }
    const timer = window.setTimeout(() => {
      controlsApiRef.current?.captureCloseupFor(
        effectiveSelectedSubKeys,
        selectedMuscleSlug,
      );
    }, 30);
    return () => window.clearTimeout(timer);
  }, [distBySlug, slugScores, subScores, themeMode, effectiveSelectedSubKeys, selectedMuscleSlug]);

  // Sync controlled camera preset smoothly when Front/Back/Left/Right angle changes
  useEffect(() => {
    if (cameraPreset) {
      controlsApiRef.current?.setCameraPreset(cameraPreset);
    }
  }, [cameraPreset]);

  const fallbackImgUrl =
    gender === 'female'
      ? activePreset === 'back'
        ? '/anatomy/body_back_female.png'
        : '/anatomy/body_front_female.png'
      : activePreset === 'back'
        ? '/anatomy/body_back.png'
        : '/anatomy/body_front.png';

  return (
    <div
      className="anatomy-stage"
      style={{ height: typeof height === 'number' ? `${height}px` : height }}
    >
      {(loading || webglError) && (
        <div className="anatomy-progressive-fallback">
          <img
            src={fallbackImgUrl}
            alt={`${gender} ${activePreset} anatomy`}
            className="anatomy-fallback-img"
          />
          <div className="anatomy-fallback-badge">
            {webglError || `Loading 3D ${gender} musculature...`}
          </div>
        </div>
      )}

      <div ref={hostRef} className="anatomy-canvas-host" />

      {/* Hover Telemetry Pill */}
      {hoveredInfo && (
        <div className="anatomy-hover-pill">
          <span className="anatomy-hover-dot" />
          <div>
            <div className="anatomy-hover-title">{hoveredInfo.label}</div>
            <div className="anatomy-hover-meta">
              {hoveredInfo.volumeKg.toLocaleString()} kg · {hoveredInfo.completedSets} sets
            </div>
          </div>
        </div>
      )}

      {/* Top-Right Vertical Tool Stack matching Reference Modal (Reset, Fullscreen, Zoom+, Zoom-) */}
      <div className="anatomy-vertical-tools">
        <button
          type="button"
          className="tool-glass-btn"
          title="Reset camera view"
          aria-label="Reset camera view"
          onClick={() => controlsApiRef.current?.resetView()}
        >
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.1">
            <path d="M3 12a9 9 0 1 0 3-6.7L3 8" />
            <path d="M3 3v5h5" />
          </svg>
        </button>

        {onToggleFullscreen && (
          <button
            type="button"
            className="tool-glass-btn"
            title="Toggle Fullscreen"
            aria-label="Toggle Fullscreen"
            onClick={onToggleFullscreen}
          >
            <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.1">
              <path d="M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7" />
            </svg>
          </button>
        )}

        <button
          type="button"
          className="tool-glass-btn"
          title="Zoom in"
          aria-label="Zoom in"
          onClick={() => controlsApiRef.current?.zoomStep(0.82)}
        >
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.1">
            <circle cx="11" cy="11" r="7" />
            <line x1="21" y1="21" x2="16.65" y2="16.65" />
            <line x1="11" y1="8" x2="11" y2="14" />
            <line x1="8" y1="11" x2="14" y2="11" />
          </svg>
        </button>

        <button
          type="button"
          className="tool-glass-btn"
          title="Zoom out"
          aria-label="Zoom out"
          onClick={() => controlsApiRef.current?.zoomStep(1.22)}
        >
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.1">
            <circle cx="11" cy="11" r="7" />
            <line x1="21" y1="21" x2="16.65" y2="16.65" />
            <line x1="8" y1="11" x2="14" y2="11" />
          </svg>
        </button>
      </div>

      {/* Bottom Angle Pills + 360 Rotation Indicator */}
      <div className={`anatomy-hud-bar ${compactHud ? 'compact' : ''}`}>
        {showAngleBar ? (
          <div className="anatomy-hud-group" role="group" aria-label="Camera angles">
            {(['front', 'back', 'left', 'right'] as const).map((angle) => (
              <button
                key={angle}
                type="button"
                className={`hud-pill-btn ${activePreset === angle ? 'active' : ''}`}
                onClick={() => controlsApiRef.current?.setCameraPreset(angle)}
              >
                {angle.charAt(0).toUpperCase() + angle.slice(1)}
              </button>
            ))}
          </div>
        ) : (
          <div />
        )}

        {showRotationBadge ? (
          <div className="anatomy-360-indicator" aria-hidden="true">
            <span>&lt;-</span>
            <strong>360°</strong>
            <span>-&gt;</span>
          </div>
        ) : (
          <div className="anatomy-hud-group">
            <button
              type="button"
              className={`hud-icon-btn ${zoomInteractive ? 'active' : ''}`}
              title="Toggle scroll wheel zoom"
              onClick={() => {
                const next = !zoomInteractive;
                setZoomInteractive(next);
                controlsApiRef.current?.setZoomEnabled(next);
              }}
            >
              {zoomInteractive ? 'Scroll Zoom On' : 'Scroll Zoom Off'}
            </button>
          </div>
        )}
      </div>
    </div>
  );
}

export const Anatomy3DCanvas = React.memo(Anatomy3DCanvasInner);
