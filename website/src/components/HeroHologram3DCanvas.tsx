import React, { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/examples/jsm/libs/meshopt_decoder.module.js';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import {
  AnatomyManifestRegion,
  fetchGlbBufferCached,
  fetchManifestCached,
} from '../utils/anatomyAssets';
import { isFabricMaterial } from '../utils/anatomyTint';

/**
 * Builds a clean low-poly 3D hex dumbbell mesh for orbiting hero gym visuals.
 */
function buildDumbbellGroup(accentHex: string): THREE.Group {
  const grp = new THREE.Group();
  const handleMat = new THREE.MeshStandardMaterial({
    color: '#cbd5e1',
    metalness: 0.72,
    roughness: 0.25,
  });
  const plateMat = new THREE.MeshStandardMaterial({
    color: '#1e293b',
    metalness: 0.48,
    roughness: 0.42,
    emissive: new THREE.Color(accentHex),
    emissiveIntensity: 0.22,
  });
  const rimMat = new THREE.MeshStandardMaterial({
    color: accentHex,
    emissive: new THREE.Color(accentHex),
    emissiveIntensity: 0.6,
    roughness: 0.25,
  });

  const bar = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.014, 0.22, 16), handleMat);
  bar.rotation.z = Math.PI / 2;
  grp.add(bar);

  for (const side of [-1, 1]) {
    const outerPlate = new THREE.Mesh(new THREE.CylinderGeometry(0.068, 0.068, 0.032, 6), plateMat);
    outerPlate.rotation.z = Math.PI / 2;
    outerPlate.position.x = side * 0.088;
    grp.add(outerPlate);

    const innerPlate = new THREE.Mesh(new THREE.CylinderGeometry(0.052, 0.052, 0.022, 6), rimMat);
    innerPlate.rotation.z = Math.PI / 2;
    innerPlate.position.x = side * 0.058;
    grp.add(innerPlate);
  }
  return grp;
}

/**
 * Transparent WebGL 3D holographic anatomy figure + orbiting 3D dumbbells + floor rings.
 * Shares cached `male.glb` binary buffer with `Anatomy3DCanvas` so there are zero
 * duplicate downloads, no rectangular image box edges, and automatic idle/visibility pause.
 */
function HeroHologram3DCanvasInner({
  mode = 'login',
  height = 540,
}: {
  mode?: 'login' | 'landing';
  height?: number | string;
}) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const [ready, setReady] = useState(false);
  const [fallbackMode, setFallbackMode] = useState(false);

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;

    const prefersReducedMotion =
      typeof window !== 'undefined' &&
      window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;

    let disposed = false;
    let rafId = 0;
    let renderer: THREE.WebGLRenderer | null = null;
    let scene: THREE.Scene | null = null;
    let camera: THREE.PerspectiveCamera | null = null;
    let controls: OrbitControls | null = null;
    let resizeObs: ResizeObserver | null = null;

    try {
      const width = Math.max(260, host.clientWidth || 460);
      const heightPx = Math.max(320, host.clientHeight || 520);

      scene = new THREE.Scene();
      camera = new THREE.PerspectiveCamera(34, width / heightPx, 0.1, 30);
      camera.position.set(mode === 'login' ? 0.66 : 0.86, 1.08, 3.3);

      renderer = new THREE.WebGLRenderer({
        antialias: true,
        alpha: true,
        powerPreference: 'high-performance',
      });
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
      renderer.setSize(width, heightPx);
      renderer.setClearColor(0x000000, 0);
      renderer.toneMapping = THREE.ACESFilmicToneMapping;
      renderer.toneMappingExposure = 1.15;
      renderer.domElement.style.display = 'block';
      renderer.domElement.style.width = '100%';
      renderer.domElement.style.height = '100%';
      renderer.domElement.style.cursor = 'grab';

      host.innerHTML = '';
      host.appendChild(renderer.domElement);

      controls = new OrbitControls(camera, renderer.domElement);
      controls.target.set(0, 0.98, 0);
      controls.enableDamping = true;
      controls.dampingFactor = 0.08;
      controls.enableZoom = false;
      controls.enablePan = false;
      controls.minPolarAngle = 0.45;
      controls.maxPolarAngle = Math.PI - 0.35;

      // Futuristic cosmic studio lighting (sapphire key + violet rim + cyan bounce)
      scene.add(new THREE.HemisphereLight('#c4b5fd', '#080d1e', 1.15));

      const sapphireKey = new THREE.DirectionalLight('#60a5fa', 2.0);
      sapphireKey.position.set(2.4, 3.4, 3.0);
      scene.add(sapphireKey);

      const violetRim = new THREE.DirectionalLight('#a855f7', 2.1);
      violetRim.position.set(-2.6, 2.0, -2.2);
      scene.add(violetRim);

      const cyanFill = new THREE.DirectionalLight('#38bdf8', 1.4);
      cyanFill.position.set(0.4, 0.6, 2.8);
      scene.add(cyanFill);

      // Floor neon holographic projection rings
      const floorGroup = new THREE.Group();
      const ring1 = new THREE.Mesh(
        new THREE.RingGeometry(0.48, 0.505, 64),
        new THREE.MeshBasicMaterial({
          color: '#38bdf8',
          side: THREE.DoubleSide,
          transparent: true,
          opacity: 0.72,
        }),
      );
      ring1.rotation.x = -Math.PI / 2;
      ring1.position.y = 0.01;
      floorGroup.add(ring1);

      const ring2 = new THREE.Mesh(
        new THREE.RingGeometry(0.32, 0.335, 56),
        new THREE.MeshBasicMaterial({
          color: '#8b5cf6',
          side: THREE.DoubleSide,
          transparent: true,
          opacity: 0.68,
        }),
      );
      ring2.rotation.x = -Math.PI / 2;
      ring2.position.y = 0.015;
      floorGroup.add(ring2);
      scene.add(floorGroup);

      // Orbiting 3D waist halo ring + satellite dumbbells
      const waistOrbitGroup = new THREE.Group();
      waistOrbitGroup.position.set(0, 1.08, 0);
      const waistHalo = new THREE.Mesh(
        new THREE.TorusGeometry(0.46, 0.005, 8, 72),
        new THREE.MeshBasicMaterial({
          color: '#38bdf8',
          transparent: true,
          opacity: 0.45,
        }),
      );
      waistHalo.rotation.x = Math.PI / 2.4;
      waistHalo.rotation.y = 0.25;
      waistOrbitGroup.add(waistHalo);

      const dbLeft = buildDumbbellGroup('#8b5cf6');
      dbLeft.position.set(-0.62, 0.16, 0.22);
      dbLeft.rotation.set(0.3, 0.5, 0.4);
      waistOrbitGroup.add(dbLeft);

      const dbRight = buildDumbbellGroup('#38bdf8');
      dbRight.position.set(0.62, -0.1, -0.2);
      dbRight.rotation.set(-0.25, -0.6, 0.35);
      waistOrbitGroup.add(dbRight);

      scene.add(waistOrbitGroup);

      // Subtle glowing space dust particles
      const pCount = 56;
      const pPos = new Float32Array(pCount * 3);
      for (let i = 0; i < pCount; i++) {
        const angle = (i / pCount) * Math.PI * 2;
        const radius = 0.55 + (i % 5) * 0.14;
        pPos[i * 3] = Math.cos(angle) * radius;
        pPos[i * 3 + 1] = 0.15 + ((i * 19) % 100) * 0.018;
        pPos[i * 3 + 2] = Math.sin(angle) * radius;
      }
      const pGeo = new THREE.BufferGeometry();
      pGeo.setAttribute('position', new THREE.BufferAttribute(pPos, 3));
      const particles = new THREE.Points(
        pGeo,
        new THREE.PointsMaterial({
          color: '#a78bfa',
          size: 0.022,
          transparent: true,
          opacity: 0.72,
        }),
      );
      scene.add(particles);

      const rigPivot = new THREE.Group();
      scene.add(rigPivot);

      let lastRenderMs = 0;
      const startTime = performance.now();

      const animate = (nowMs: number) => {
        if (disposed) return;
        rafId = window.requestAnimationFrame(animate);
        if (document.hidden) return;
        // Cap smooth ambient preview to ~30fps to preserve laptop battery & UI responsiveness
        if (nowMs - lastRenderMs < 32) return;
        lastRenderMs = nowMs;

        const t = (nowMs - startTime) * 0.001;
        if (!prefersReducedMotion) {
          rigPivot.rotation.y = Math.sin(t * 0.45) * 0.28 + (mode === 'login' ? -0.18 : 0.18);
          waistOrbitGroup.rotation.y = t * 0.42;
          dbLeft.rotation.y += 0.018;
          dbRight.rotation.y -= 0.018;
          particles.rotation.y = -t * 0.12;
        }
        controls?.update();
        if (renderer && scene && camera) {
          renderer.render(scene, camera);
        }
      };

      resizeObs = new ResizeObserver((entries) => {
        if (disposed || !renderer || !camera) return;
        for (const entry of entries) {
          const w = Math.max(260, Math.floor(entry.contentRect.width));
          const h = Math.max(320, Math.floor(entry.contentRect.height));
          camera.aspect = w / h;
          camera.updateProjectionMatrix();
          renderer.setSize(w, h);
        }
      });
      resizeObs.observe(host);

      Promise.all([
        fetchManifestCached(),
        fetchGlbBufferCached('/anatomy/male.glb'),
        MeshoptDecoder.ready,
      ])
        .then(([manifest, buffer]) => {
          if (disposed || !scene) return;
          const loader = new GLTFLoader();
          loader.setMeshoptDecoder(
            MeshoptDecoder as unknown as Parameters<GLTFLoader['setMeshoptDecoder']>[0],
          );

          loader.parse(
            buffer.slice(0),
            '',
            (gltf) => {
              if (disposed) return;
              const root = gltf.scene;
              const box = new THREE.Box3().setFromObject(root);
              const size = box.getSize(new THREE.Vector3());
              const center = box.getCenter(new THREE.Vector3());
              const s = size.y > 0.01 ? 1.92 / size.y : 1;
              root.scale.setScalar(s);
              root.position.set(-center.x * s, -box.min.y * s + 0.01, -center.z * s);

              const regionByNode = new Map<string, AnatomyManifestRegion>();
              const regionByMat = new Map<string, AnatomyManifestRegion>();
              for (const r of manifest?.regions || []) {
                regionByNode.set(r.nodeName, r);
                if (r.materialName) regionByMat.set(r.materialName, r);
              }

              root.traverse((obj) => {
                if (!(obj instanceof THREE.Mesh)) return;
                const origMatName = Array.isArray(obj.material)
                  ? obj.material[0]?.name || ''
                  : obj.material?.name || '';
                const reg =
                  regionByNode.get(obj.name) ||
                  regionByNode.get(obj.parent?.name || '') ||
                  regionByMat.get(origMatName);

                // The model's own texture carries the muscle fibres; it stores brightness
                // divided by 1.6 and the skin is a light grey, hence the brighter colours.
                const original = Array.isArray(obj.material) ? obj.material[0] : obj.material;
                const map = (original as THREE.MeshStandardMaterial | undefined)?.map ?? null;
                const isUpperBody = reg?.muscleSlug === 'chest' || reg?.muscleSlug === 'shoulders';
                const look = isFabricMaterial(origMatName)
                  ? { color: '#8fa3e8', bright: 1.9, glow: '#1b2a5c', glowStrength: 0.6 }
                  : reg
                    ? { color: isUpperBody ? '#7c5cff' : '#5b6cf9', bright: 3.2, glow: '#3b38d8', glowStrength: 1.5 }
                    : { color: '#b7d4ff', bright: 1.9, glow: '#38bdf8', glowStrength: 0.6 };
                const mat = new THREE.MeshStandardMaterial({
                  map,
                  color: new THREE.Color(look.color).multiplyScalar(look.bright),
                  emissive: new THREE.Color(look.glow),
                  emissiveMap: map,
                  emissiveIntensity: look.glowStrength,
                  roughness: 0.42,
                  metalness: 0.12,
                });
                original?.dispose();
                obj.material = mat;
              });

              rigPivot.add(root);
              setReady(true);
              if (!prefersReducedMotion) {
                rafId = window.requestAnimationFrame(animate);
              } else if (renderer && scene && camera) {
                renderer.render(scene, camera);
              }
            },
            () => {
              if (!disposed) setFallbackMode(true);
            },
          );
        })
        .catch(() => {
          if (!disposed) setFallbackMode(true);
        });

      return () => {
        disposed = true;
        if (rafId) window.cancelAnimationFrame(rafId);
        resizeObs?.disconnect();
        controls?.dispose();
        if (scene) {
          scene.traverse((obj) => {
            if (obj instanceof THREE.Mesh || obj instanceof THREE.Points) {
              obj.geometry?.dispose();
              (obj.material as THREE.MeshStandardMaterial).map?.dispose();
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
    } catch {
      setFallbackMode(true);
      return () => {
        disposed = true;
      };
    }
  }, [mode]);

  return (
    <div
      className="hero-3d-stage"
      style={{ height: typeof height === 'number' ? `${height}px` : height }}
    >
      {fallbackMode && (
        <img
          src="/anatomy/body_front.png"
          alt="3D Muscular Anatomy Visualization"
          className="hero-3d-fallback-img"
        />
      )}
      {!ready && !fallbackMode && (
        <div className="hero-3d-shimmer" aria-hidden="true">
          <div className="hero-3d-ring-pulse" />
        </div>
      )}
      <div ref={hostRef} className="anatomy-canvas-host" />
    </div>
  );
}

export const HeroHologram3DCanvas = React.memo(HeroHologram3DCanvasInner);
