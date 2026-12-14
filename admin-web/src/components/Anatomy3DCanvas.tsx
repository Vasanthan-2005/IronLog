import React, { useEffect, useMemo, useRef, useState } from 'react';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/examples/jsm/libs/meshopt_decoder.module.js';
import type { AnatomyProfileDto } from '../api';

export interface AnatomyManifestRegion {
  id: string;
  nodeName: string;
  subKey: string;
  materialName: string;
  muscleSlug: string;
  label: string;
  side?: string;
  focusTarget?: [number, number, number];
  focusDir?: [number, number, number];
}

interface AnatomyManifest {
  version: number;
  regions: AnatomyManifestRegion[];
}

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
  selectedMuscleSlug?: string | null;
  onSelectMuscle?: (muscle: MuscleSelectionInfo | null) => void;
  compactHud?: boolean;
  height?: number | string;
}

type CameraPreset = 'front' | 'back';

// Module-level binary + manifest caches eliminate repeat network/decode stalls across navigation.
const glbBufferCache = new Map<string, Promise<ArrayBuffer>>();
let manifestCachePromise: Promise<AnatomyManifest | null> | null = null;

function fetchGlbBufferCached(url: string): Promise<ArrayBuffer> {
  const existing = glbBufferCache.get(url);
  if (existing) return existing;
  const req = fetch(url, { cache: 'force-cache' }).then((res) => {
    if (!res.ok) throw new Error(`HTTP ${res.status} loading ${url}`);
    return res.arrayBuffer();
  });
  req.catch(() => glbBufferCache.delete(url));
  glbBufferCache.set(url, req);
  return req;
}

function fetchManifestCached(): Promise<AnatomyManifest | null> {
  if (manifestCachePromise) return manifestCachePromise;
  manifestCachePromise = fetch('/anatomy/anatomy_manifest.json', { cache: 'force-cache' })
    .then((res) => (res.ok ? (res.json() as Promise<AnatomyManifest>) : null))
    .catch(() => null);
  return manifestCachePromise;
}

function clamp01(v: number): number {
  return Math.max(0, Math.min(1, v));
}

function scoreToHeatColor(score: number, themeMode: 'dark' | 'light'): {
  color: THREE.Color;
  emissive: THREE.Color;
  emissiveIntensity: number;
} {
  if (score <= 0.01) {
    // Realistic anatomical crimson-muscle base tint so figure remains anatomically detailed even at 0 volume.
    return themeMode === 'dark'
      ? {
          color: new THREE.Color('#6b2d3c'),
          emissive: new THREE.Color('#1e1b4b'),
          emissiveIntensity: 0.06,
        }
      : {
          color: new THREE.Color('#b85d6c'),
          emissive: new THREE.Color('#311020'),
          emissiveIntensity: 0.03,
        };
  }

  // Perceptual curve keeps moderate muscles legible alongside heavy leg/back compounds.
  const t = Math.pow(clamp01(score), 0.78);
  const lowColor = new THREE.Color('#facc15'); // Light yellow/gold
  const midColor = new THREE.Color('#fb923c'); // Vibrant orange
  const highColor = new THREE.Color('#ef4444'); // Crimson flame red

  const color =
    t < 0.45
      ? lowColor.clone().lerp(midColor, t / 0.45)
      : midColor.clone().lerp(highColor, (t - 0.45) / 0.55);

  return {
    color,
    emissive: color.clone(),
    emissiveIntensity: themeMode === 'dark' ? 0.16 + t * 0.24 : 0.08 + t * 0.14,
  };
}

function Anatomy3DCanvasInner({
  gender,
  profile,
  themeMode = 'dark',
  selectedSubKey = null,
  selectedMuscleSlug = null,
  onSelectMuscle,
  compactHud = false,
  height = 520,
}: Anatomy3DCanvasProps) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const [preset, setPreset] = useState<CameraPreset>('front');
  const [hoveredInfo, setHoveredInfo] = useState<MuscleSelectionInfo | null>(null);
  const [loading, setLoading] = useState<boolean>(true);
  const [webglError, setWebglError] = useState<string | null>(null);
  const [zoomInteractive, setZoomInteractive] = useState<boolean>(true);

  const onSelectRef = useRef(onSelectMuscle);
  onSelectRef.current = onSelectMuscle;

  // Compute normalized activation scores from real workout volume per muscle slug.
  const { distBySlug, maxVolKg, slugScores } = useMemo(() => {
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
    return { distBySlug: map, maxVolKg: maxV, slugScores: scores };
  }, [profile]);

  const dataRef = useRef({
    distBySlug,
    slugScores,
    themeMode,
    selectedSubKey,
    selectedMuscleSlug,
  });
  dataRef.current = {
    distBySlug,
    slugScores,
    themeMode,
    selectedSubKey,
    selectedMuscleSlug,
  };

  // Refs to trigger smooth camera focus & material re-tint without rebuilding the WebGL scene.
  const controlsApiRef = useRef<{
    setCameraPreset: (p: CameraPreset) => void;
    zoomStep: (factor: number) => void;
    resetView: () => void;
    focusMuscle: (subKey: string | null, slug: string | null) => void;
    refreshMaterials: () => void;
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
      let rigScale = 1;
      const rigOffset = new THREE.Vector3();
    let hoveredMesh: THREE.Mesh | null = null;

    // Smooth one-shot camera lerp state (halts automatically when settled -> 0% idle CPU!)
    let lerpActive = false;
    const desiredCamPos = new THREE.Vector3(0, 1.05, 2.65);
    const desiredTarget = new THREE.Vector3(0, 0.96, 0);
    const defaultFrontPos = new THREE.Vector3(0, 1.05, 2.65);
    const defaultTarget = new THREE.Vector3(0, 0.96, 0);

    const requestRender = () => {
      if (disposed || rafId !== 0 || !renderer || !scene || !camera || !controls) return;
      rafId = window.requestAnimationFrame(() => {
        rafId = 0;
        if (disposed || !renderer || !scene || !camera || !controls) return;

        let needsMoreFrames = false;
        if (lerpActive) {
          camera.position.lerp(desiredCamPos, 0.14);
          controls.target.lerp(desiredTarget, 0.14);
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
      const width = Math.max(240, host.clientWidth || 420);
      const heightPx = Math.max(300, host.clientHeight || 500);

      scene = new THREE.Scene();

      camera = new THREE.PerspectiveCamera(34, width / heightPx, 0.1, 40);
      camera.position.copy(defaultFrontPos);

      renderer = new THREE.WebGLRenderer({
        antialias: true,
        alpha: true,
        powerPreference: 'high-performance',
      });
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
      renderer.setSize(width, heightPx);
      renderer.shadowMap.enabled = false;
      renderer.toneMapping = THREE.ACESFilmicToneMapping;
      renderer.toneMappingExposure = 1.08;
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
      controls.minDistance = 1.1;
      controls.maxDistance = 4.5;
      controls.minPolarAngle = 0.35;
      controls.maxPolarAngle = Math.PI - 0.25;
      controls.addEventListener('change', requestRender);

      // Clean 3-point futuristic cosmic lighting without shadow pass overhead
      const hemi = new THREE.HemisphereLight('#c4b5fd', '#090d1f', 1.15);
      scene.add(hemi);

      const keyLight = new THREE.DirectionalLight('#f8fafc', 1.75);
      keyLight.position.set(2.4, 3.6, 3.2);
      scene.add(keyLight);

      const backKeyLight = new THREE.DirectionalLight('#e2e8f0', 1.15);
      backKeyLight.position.set(-1.6, 2.4, -3.2);
      scene.add(backKeyLight);

      const violetRim = new THREE.DirectionalLight('#8b5cf6', 1.35);
      violetRim.position.set(-2.8, 1.4, -1.2);
      scene.add(violetRim);

      const cyanRim = new THREE.DirectionalLight('#38bdf8', 1.05);
      cyanRim.position.set(2.6, 1.1, -1.4);
      scene.add(cyanRim);

      // Holographic pedestal ring on floor (static geometry -> zero per-frame redraws)
      const ringGeoOuter = new THREE.RingGeometry(0.48, 0.505, 64);
      const ringMatOuter = new THREE.MeshBasicMaterial({
        color: themeMode === 'dark' ? '#6366f1' : '#7c3aed',
        side: THREE.DoubleSide,
        transparent: true,
        opacity: 0.55,
      });
      const ringOuter = new THREE.Mesh(ringGeoOuter, ringMatOuter);
      ringOuter.rotation.x = -Math.PI / 2;
      ringOuter.position.y = 0.004;
      scene.add(ringOuter);

      const ringGeoInner = new THREE.RingGeometry(0.32, 0.334, 48);
      const ringMatInner = new THREE.MeshBasicMaterial({
        color: '#38bdf8',
        side: THREE.DoubleSide,
        transparent: true,
        opacity: 0.42,
      });
      const ringInner = new THREE.Mesh(ringGeoInner, ringMatInner);
      ringInner.rotation.x = -Math.PI / 2;
      ringInner.position.y = 0.006;
      scene.add(ringInner);

      const applyMaterialColors = () => {
        const {
          slugScores: sMap,
          themeMode: tm,
          selectedSubKey: selSub,
          selectedMuscleSlug: selSlug,
        } = dataRef.current;

        for (const [mesh, meta] of regionMeshMap.entries()) {
          const slug = meta.region.muscleSlug;
          const score = sMap.get(slug) || 0;
          const heat = scoreToHeatColor(score, tm);
          const isSelected =
            (Boolean(selSub) && meta.region.subKey === selSub) ||
            (!selSub && Boolean(selSlug) && slug === selSlug);
          const isHovered = mesh === hoveredMesh;

          if (isSelected) {
            meta.mat.color.copy(score > 0.01 ? heat.color : new THREE.Color('#a855f7'));
            meta.mat.emissive.set('#38bdf8');
            meta.mat.emissiveIntensity = 0.45;
            meta.mat.roughness = 0.36;
          } else if (isHovered) {
            meta.mat.color.copy(heat.color.clone().lerp(new THREE.Color('#38bdf8'), 0.28));
            meta.mat.emissive.set('#6366f1');
            meta.mat.emissiveIntensity = 0.36;
            meta.mat.roughness = 0.4;
          } else {
            meta.mat.color.copy(heat.color);
            meta.mat.emissive.copy(heat.emissive);
            meta.mat.emissiveIntensity = heat.emissiveIntensity;
            meta.mat.roughness = 0.54;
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

      controlsApiRef.current = {
        setCameraPreset: (p: CameraPreset) => {
          setPreset(p);
          if (p === 'back') {
            startCameraTween(
              new THREE.Vector3(0, defaultFrontPos.y, -defaultFrontPos.z),
              defaultTarget,
            );
          } else {
            startCameraTween(defaultFrontPos, defaultTarget);
          }
        },
        zoomStep: (factor: number) => {
          if (!camera || !controls) return;
          const offset = camera.position.clone().sub(controls.target);
          const nextDist = Math.max(controls.minDistance, Math.min(controls.maxDistance, offset.length() * factor));
          offset.setLength(nextDist);
          startCameraTween(controls.target.clone().add(offset), controls.target.clone());
        },
        resetView: () => {
          setPreset('front');
          onSelectRef.current?.(null);
          startCameraTween(defaultFrontPos, defaultTarget);
        },
        focusMuscle: (subKey: string | null, slug: string | null) => {
          const region =
            (subKey && regionBySubKey.get(subKey)) ||
            (slug && regionBySlug.get(slug)) ||
            null;
          if (!region?.focusTarget) return;
          const tgt = new THREE.Vector3(...region.focusTarget)
            .multiplyScalar(rigScale)
            .add(rigOffset);
          const dir = new THREE.Vector3(...(region.focusDir || [0, 0.08, 1])).normalize();
          const camPos = tgt.clone().add(dir.multiplyScalar(1.35));
          startCameraTween(camPos, tgt);
        },
        refreshMaterials: applyMaterialColors,
        setZoomEnabled: (enabled: boolean) => {
          if (controls) controls.enableZoom = enabled;
        },
      };

      // Raycasting on pointer move / click without forcing continuous loop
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
        const score = dataRef.current.slugScores.get(region.muscleSlug) || 0;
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
        if (dist > 6) return; // Dragging orbit, not a click
        const hit = findHitRegion(ev.clientX, ev.clientY);
        if (hit) {
          onSelectRef.current?.(toSelectionInfo(hit.meta.region));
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

      // Load manifest + cached GLB ArrayBuffer cleanly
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

              // Center figure cleanly above holographic floor rings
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
                    color: '#6b2d3c',
                    roughness: 0.54,
                    metalness: 0.08,
                  });
                  if (Array.isArray(obj.material)) {
                    obj.material.forEach((m) => m.dispose());
                  } else if (obj.material) {
                    obj.material.dispose();
                  }
                  obj.material = mat;
                  regionMeshMap.set(obj, { region, mat });
                } else {
                  // Tendons / skeletal fascia / base mesh -> soft luminous slate-ivory
                  const isBase = obj.name.toLowerCase().includes('body') || obj.name.toLowerCase().includes('skin');
                  const neutralMat = new THREE.MeshStandardMaterial({
                    color: isBase ? '#1e293b' : '#cbd5e1',
                    roughness: isBase ? 0.72 : 0.45,
                    metalness: 0.06,
                    transparent: isBase,
                    opacity: isBase ? 0.45 : 0.85,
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
              defaultFrontPos.set(0, 1.02, 2.75);
              defaultTarget.set(0, 0.96, 0);
              camera.position.copy(defaultFrontPos);
              controls.target.copy(defaultTarget);
              controls.update();

              applyMaterialColors();
              setLoading(false);
              requestRender();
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

  // Sync dynamic colors when workout metrics, theme, or selection change without tearing down WebGL!
  useEffect(() => {
    controlsApiRef.current?.refreshMaterials();
  }, [distBySlug, slugScores, themeMode, selectedSubKey, selectedMuscleSlug]);

  // Focus camera gently when a muscle is selected from outside (e.g. Muscle Explorer / Muscle Bars)
  useEffect(() => {
    if (selectedSubKey || selectedMuscleSlug) {
      controlsApiRef.current?.focusMuscle(selectedSubKey, selectedMuscleSlug);
    }
  }, [selectedSubKey, selectedMuscleSlug]);

  const fallbackImgUrl =
    gender === 'female'
      ? preset === 'back'
        ? '/anatomy/body_back_female.png'
        : '/anatomy/body_front_female.png'
      : preset === 'back'
        ? '/anatomy/body_back.png'
        : '/anatomy/body_front.png';

  return (
    <div
      className="anatomy-stage"
      style={{ height: typeof height === 'number' ? `${height}px` : height }}
    >
      {/* Progressive instant anatomy visual shown during fast cached decode or WebGL fallback */}
      {(loading || webglError) && (
        <div className="anatomy-progressive-fallback">
          <img
            src={fallbackImgUrl}
            alt={`${gender} ${preset} anatomy`}
            className="anatomy-fallback-img"
          />
          <div className="anatomy-fallback-badge">
            {webglError || `Loading 3D ${gender} anatomy (${Math.round(maxVolKg).toLocaleString()} kg peak)...`}
          </div>
        </div>
      )}

      <div ref={hostRef} className="anatomy-canvas-host" />

      {/* Top HUD: Hover Telemetry Pill */}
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

      {/* Bottom HUD matching reference Frames 4 & 5: Front/Back + Rotate/Zoom/Reset */}
      <div className={`anatomy-hud-bar ${compactHud ? 'compact' : ''}`}>
        <div className="anatomy-hud-group">
          <button
            type="button"
            className={`hud-pill-btn ${preset === 'front' ? 'active' : ''}`}
            onClick={() => controlsApiRef.current?.setCameraPreset('front')}
          >
            Front
          </button>
          <button
            type="button"
            className={`hud-pill-btn ${preset === 'back' ? 'active' : ''}`}
            onClick={() => controlsApiRef.current?.setCameraPreset('back')}
          >
            Back
          </button>
        </div>

        <div className="anatomy-hud-group">
          <button
            type="button"
            className="hud-icon-btn"
            title="Switch Front / Back orbit"
            onClick={() =>
              controlsApiRef.current?.setCameraPreset(preset === 'front' ? 'back' : 'front')
            }
          >
            Rotate
          </button>
          <button
            type="button"
            className={`hud-icon-btn ${zoomInteractive ? 'active' : ''}`}
            title="Toggle wheel zoom / Zoom in"
            onClick={() => {
              const next = !zoomInteractive;
              setZoomInteractive(next);
              controlsApiRef.current?.setZoomEnabled(next);
              controlsApiRef.current?.zoomStep(0.86);
            }}
          >
            Zoom +
          </button>
          <button
            type="button"
            className="hud-icon-btn"
            title="Reset 3D view"
            onClick={() => controlsApiRef.current?.resetView()}
          >
            Reset
          </button>
        </div>
      </div>
    </div>
  );
}

export const Anatomy3DCanvas = React.memo(Anatomy3DCanvasInner);
