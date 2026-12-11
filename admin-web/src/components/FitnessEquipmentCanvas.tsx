import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';

/**
 * 3D Fitness Hardware Showcase (Olympic Barbell + Calibrated Weight Plates + Dumbbells + Kettlebell)
 * built with Three.js. Provides lightweight ambient lighting mode for dashboard pages
 * and automatic SVG fallback when WebGL is disabled or constrained.
 */
export function FitnessEquipmentCanvas({
  mode = 'hero',
  themeMode = 'dark',
}: {
  mode?: 'hero' | 'ambient';
  themeMode?: 'dark' | 'light';
}) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const [webglUnavailable, setWebglUnavailable] = useState(false);

  useEffect(() => {
    const container = hostRef.current;
    if (!container) return;

    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({
        antialias: true,
        alpha: true,
        powerPreference: 'high-performance',
      });
    } catch {
      setWebglUnavailable(true);
      return;
    }

    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, mode === 'hero' ? 2 : 1.35));
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = themeMode === 'light' ? 1.08 : 1.2;
    const width = Math.max(container.clientWidth, 320);
    const height = Math.max(container.clientHeight, 320);
    renderer.setSize(width, height);
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';
    container.innerHTML = '';
    container.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(40, width / height, 0.1, 100);
    camera.position.set(0, mode === 'hero' ? 1.15 : 2.1, mode === 'hero' ? 6.4 : 9.4);

    // Sports-science gym studio lighting
    const ambientLight = new THREE.AmbientLight(
      themeMode === 'light' ? 0xf8fafc : 0xdbeafe,
      themeMode === 'light' ? 1.1 : 0.75,
    );
    scene.add(ambientLight);

    const emberKey = new THREE.SpotLight(0xff6b35, mode === 'hero' ? 52 : 24, 24, Math.PI / 4, 0.45, 1.3);
    emberKey.position.set(4.6, 5.2, 5.5);
    scene.add(emberKey);

    const coolRim = new THREE.DirectionalLight(0x38bdf8, mode === 'hero' ? 2.2 : 1.15);
    coolRim.position.set(-5.0, 3.0, -3.5);
    scene.add(coolRim);

    const fillLight = new THREE.DirectionalLight(0xf1f5f9, themeMode === 'light' ? 1.6 : 0.95);
    fillLight.position.set(0.4, -2.5, 4.5);
    scene.add(fillLight);

    const masterGroup = new THREE.Group();
    scene.add(masterGroup);

    const disposables: Array<{ dispose: () => void }> = [];
    const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
      disposables.push(g);
      return g;
    };
    const trackMat = <T extends THREE.Material>(m: T): T => {
      disposables.push(m);
      return m;
    };

    const chromeMat = trackMat(
      new THREE.MeshStandardMaterial({
        color: themeMode === 'light' ? 0xcbd5e1 : 0xe2e8f0,
        metalness: 0.92,
        roughness: 0.18,
      }),
    );
    const knurlMat = trackMat(
      new THREE.MeshStandardMaterial({
        color: themeMode === 'light' ? 0x94a3b8 : 0x64748b,
        metalness: 0.85,
        roughness: 0.46,
      }),
    );
    const darkRubberMat = trackMat(
      new THREE.MeshStandardMaterial({
        color: themeMode === 'light' ? 0x1e293b : 0x141923,
        metalness: 0.22,
        roughness: 0.58,
      }),
    );

    const buildCalibratedPlate = (radius: number, thickness: number, colorHex: number) => {
      const plateGroup = new THREE.Group();
      const bodyMat = trackMat(
        new THREE.MeshStandardMaterial({
          color: colorHex,
          metalness: 0.28,
          roughness: 0.36,
        }),
      );
      const disc = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(radius, radius, thickness, 40)),
        bodyMat,
      );
      disc.rotation.z = Math.PI / 2;
      plateGroup.add(disc);

      const outerRim = new THREE.Mesh(
        trackGeo(new THREE.TorusGeometry(radius * 0.94, thickness * 0.28, 12, 40)),
        darkRubberMat,
      );
      outerRim.rotation.y = Math.PI / 2;
      plateGroup.add(outerRim);

      const innerHub = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(radius * 0.24, radius * 0.24, thickness * 1.15, 24)),
        chromeMat,
      );
      innerHub.rotation.z = Math.PI / 2;
      plateGroup.add(innerHub);

      return plateGroup;
    };

    // 1. Central Loaded Olympic Barbell Assembly
    const barbellGroup = new THREE.Group();
    const shaft = new THREE.Mesh(
      trackGeo(new THREE.CylinderGeometry(0.055, 0.055, 4.9, 24)),
      chromeMat,
    );
    shaft.rotation.z = Math.PI / 2;
    barbellGroup.add(shaft);

    for (const side of [-1, 1]) {
      // Knurled grip band
      const knurl = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(0.059, 0.059, 0.85, 24)),
        knurlMat,
      );
      knurl.rotation.z = Math.PI / 2;
      knurl.position.x = side * 0.9;
      barbellGroup.add(knurl);

      // Machined sleeve & inner stop collar
      const stopCollar = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(0.11, 0.11, 0.09, 24)),
        chromeMat,
      );
      stopCollar.rotation.z = Math.PI / 2;
      stopCollar.position.x = side * 1.62;
      barbellGroup.add(stopCollar);

      const sleeve = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(0.088, 0.088, 0.92, 24)),
        chromeMat,
      );
      sleeve.rotation.z = Math.PI / 2;
      sleeve.position.x = side * 2.08;
      barbellGroup.add(sleeve);

      // Competition Olympic Plates: 25kg Crimson Ember, 20kg Titanium Cobalt, 10kg Onyx
      const plate25 = buildCalibratedPlate(0.92, 0.14, 0xf24423);
      plate25.position.x = side * 1.76;
      barbellGroup.add(plate25);

      const plate20 = buildCalibratedPlate(0.84, 0.12, 0x0ea5e9);
      plate20.position.x = side * 1.93;
      barbellGroup.add(plate20);

      const plate15 = buildCalibratedPlate(0.7, 0.11, 0xf59e0b);
      plate15.position.x = side * 2.09;
      barbellGroup.add(plate15);

      const lockCollar = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(0.13, 0.13, 0.1, 24)),
        darkRubberMat,
      );
      lockCollar.rotation.z = Math.PI / 2;
      lockCollar.position.x = side * 2.24;
      barbellGroup.add(lockCollar);
    }

    barbellGroup.position.set(mode === 'hero' ? 0 : 1.1, mode === 'hero' ? 0.18 : 0.45, 0);
    barbellGroup.rotation.set(0.24, -0.35, 0.12);
    masterGroup.add(barbellGroup);

    // 2. Knurled Chrome + Hex/Round Dumbbell
    const dumbbellGroup = new THREE.Group();
    const dbBar = new THREE.Mesh(
      trackGeo(new THREE.CylinderGeometry(0.045, 0.045, 1.0, 20)),
      chromeMat,
    );
    dbBar.rotation.z = Math.PI / 2;
    dumbbellGroup.add(dbBar);
    for (const s of [-1, 1]) {
      const head = new THREE.Mesh(
        trackGeo(new THREE.CylinderGeometry(0.28, 0.28, 0.24, 6)),
        darkRubberMat,
      );
      head.rotation.z = Math.PI / 2;
      head.position.x = s * 0.48;
      dumbbellGroup.add(head);

      const accentBand = new THREE.Mesh(
        trackGeo(new THREE.TorusGeometry(0.23, 0.024, 10, 6)),
        trackMat(
          new THREE.MeshStandardMaterial({
            color: 0xff6b35,
            emissive: 0xff6b35,
            emissiveIntensity: 0.35,
            roughness: 0.3,
          }),
        ),
      );
      accentBand.rotation.y = Math.PI / 2;
      accentBand.position.x = s * 0.61;
      dumbbellGroup.add(accentBand);
    }
    dumbbellGroup.position.set(-2.35, -0.95, 1.1);
    dumbbellGroup.rotation.set(0.5, 0.65, -0.32);
    if (mode === 'hero') masterGroup.add(dumbbellGroup);

    // 3. Cast-Iron Kettlebell
    const kettleGroup = new THREE.Group();
    const kbBody = new THREE.Mesh(
      trackGeo(new THREE.SphereGeometry(0.36, 28, 24)),
      darkRubberMat,
    );
    kbBody.scale.set(1, 0.92, 1);
    kettleGroup.add(kbBody);
    const kbHandle = new THREE.Mesh(
      trackGeo(new THREE.TorusGeometry(0.25, 0.055, 16, 32, Math.PI * 1.18)),
      trackMat(
        new THREE.MeshStandardMaterial({
          color: 0x38bdf8,
          metalness: 0.72,
          roughness: 0.26,
        }),
      ),
    );
    kbHandle.position.y = 0.28;
    kbHandle.rotation.z = -0.18;
    kettleGroup.add(kbHandle);
    kettleGroup.position.set(2.45, -1.05, 0.85);
    kettleGroup.rotation.set(0.15, -0.55, 0.14);
    if (mode === 'hero') masterGroup.add(kettleGroup);

    // 4. Calibrated Floor Platform Rings
    const platformRingOuter = new THREE.Mesh(
      trackGeo(new THREE.RingGeometry(2.55, 2.61, 80)),
      trackMat(
        new THREE.MeshBasicMaterial({
          color: themeMode === 'light' ? 0x0284c7 : 0x38bdf8,
          transparent: true,
          opacity: mode === 'hero' ? 0.34 : 0.16,
          side: THREE.DoubleSide,
        }),
      ),
    );
    platformRingOuter.rotation.x = Math.PI / 2;
    platformRingOuter.position.y = -1.6;
    masterGroup.add(platformRingOuter);

    const platformRingInner = new THREE.Mesh(
      trackGeo(new THREE.RingGeometry(1.78, 1.82, 64)),
      trackMat(
        new THREE.MeshBasicMaterial({
          color: 0xff6b35,
          transparent: true,
          opacity: mode === 'hero' ? 0.28 : 0.12,
          side: THREE.DoubleSide,
        }),
      ),
    );
    platformRingInner.rotation.x = Math.PI / 2;
    platformRingInner.position.y = -1.6;
    masterGroup.add(platformRingInner);

    // Subtle pointer parallax
    let targetPtrX = 0;
    let targetPtrY = 0;
    const onPointerMove = (e: PointerEvent) => {
      const rect = container.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return;
      targetPtrX = ((e.clientX - rect.left) / rect.width - 0.5) * 0.7;
      targetPtrY = ((e.clientY - rect.top) / rect.height - 0.5) * 0.5;
    };
    window.addEventListener('pointermove', onPointerMove, { passive: true });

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
    let disposed = false;
    const clock = new THREE.Clock();

    const renderFrame = () => {
      if (disposed) return;
      rafId = window.requestAnimationFrame(renderFrame);
      if (document.hidden) return;
      const t = clock.getElapsedTime();

      if (mode === 'hero') {
        barbellGroup.rotation.y = -0.35 + Math.sin(t * 0.52) * 0.26 + targetPtrX * 0.65;
        barbellGroup.rotation.x = 0.22 + Math.cos(t * 0.4) * 0.08 - targetPtrY * 0.45;
        barbellGroup.position.y = 0.2 + Math.sin(t * 0.85) * 0.08;

        dumbbellGroup.rotation.y = 0.65 + t * 0.42;
        dumbbellGroup.position.y = -0.92 + Math.cos(t * 1.1) * 0.09;

        kettleGroup.rotation.y = -0.55 - t * 0.34;
        kettleGroup.position.y = -1.02 + Math.sin(t * 1.0 + 1.2) * 0.08;
      } else {
        masterGroup.rotation.y = t * 0.08 + targetPtrX * 0.2;
        barbellGroup.position.y = 0.45 + Math.sin(t * 0.45) * 0.06;
      }

      renderer.render(scene, camera);
    };
    renderFrame();

    return () => {
      disposed = true;
      window.cancelAnimationFrame(rafId);
      window.removeEventListener('pointermove', onPointerMove);
      resizeObserver.disconnect();
      for (const item of disposables) item.dispose();
      renderer.dispose();
    };
  }, [mode, themeMode]);

  if (webglUnavailable) {
    return (
      <div
        className={
          mode === 'hero' ? 'equipment-canvas equipment-fallback' : 'ambient-bg-canvas equipment-fallback'
        }
        aria-hidden="true"
      >
        <svg viewBox="0 0 420 220" width="88%" style={{ opacity: mode === 'hero' ? 0.55 : 0.16 }}>
          <rect x="65" y="104" width="290" height="12" rx="6" fill="currentColor" opacity="0.5" />
          <rect x="35" y="54" width="22" height="112" rx="6" fill="#ff6b35" opacity="0.8" />
          <rect x="60" y="64" width="18" height="92" rx="5" fill="#38bdf8" opacity="0.8" />
          <rect x="363" y="54" width="22" height="112" rx="6" fill="#ff6b35" opacity="0.8" />
          <rect x="342" y="64" width="18" height="92" rx="5" fill="#38bdf8" opacity="0.8" />
        </svg>
      </div>
    );
  }

  return (
    <div
      ref={hostRef}
      className={mode === 'hero' ? 'equipment-canvas' : 'ambient-bg-canvas'}
      aria-hidden="true"
    />
  );
}
