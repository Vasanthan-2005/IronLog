import { useEffect, useRef } from 'react';
import * as THREE from 'three';

export type SceneMode = 'login' | 'overview' | 'users' | 'userDetail';

/**
 * Full-viewport interactive Three.js futuristic 3D scene:
 * - Animated wave-displaced cyber horizon mesh
 * - Multi-axis kinetic gyroscope rings + geodesic reactor core
 * - Orbiting satellite beacons & volumetric particle nebula
 * - Smooth camera/cluster interpolation keyed to active route + pointer + scroll
 */
export function IntelligenceOrbCanvas({
  sceneMode = 'login',
}: {
  sceneMode?: SceneMode;
}) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  const modeRef = useRef<SceneMode>(sceneMode);

  useEffect(() => {
    modeRef.current = sceneMode;
  }, [sceneMode]);

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;

    let rafId = 0;
    let renderer: THREE.WebGLRenderer | null = null;
    try {
      renderer = new THREE.WebGLRenderer({
        antialias: true,
        alpha: true,
        powerPreference: 'high-performance',
      });
    } catch {
      return;
    }

    const dpr = Math.min(window.devicePixelRatio || 1, 1.65);
    renderer.setPixelRatio(dpr);
    renderer.setSize(window.innerWidth, window.innerHeight);
    host.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    scene.fog = new THREE.FogExp2(0x04070d, 0.055);

    const camera = new THREE.PerspectiveCamera(
      50,
      window.innerWidth / window.innerHeight,
      0.1,
      120,
    );
    camera.position.set(0, 0.7, 7.6);

    // Master kinetic assembly
    const reactorGroup = new THREE.Group();
    reactorGroup.position.set(2.0, 0.35, 0);
    scene.add(reactorGroup);

    // 1. Outer geodesic hologram lattice
    const outerGeo = new THREE.IcosahedronGeometry(2.15, 2);
    const outerWireGeo = new THREE.WireframeGeometry(outerGeo);
    const outerWireMat = new THREE.LineBasicMaterial({
      color: 0x38bdf8,
      transparent: true,
      opacity: 0.22,
    });
    const outerCage = new THREE.LineSegments(outerWireGeo, outerWireMat);
    reactorGroup.add(outerCage);

    // 2. Inner ember octahedron + knot core
    const innerGeo = new THREE.OctahedronGeometry(1.12, 1);
    const innerWireGeo = new THREE.WireframeGeometry(innerGeo);
    const innerMat = new THREE.LineBasicMaterial({
      color: 0xff6b35,
      transparent: true,
      opacity: 0.38,
    });
    const innerCore = new THREE.LineSegments(innerWireGeo, innerMat);
    reactorGroup.add(innerCore);

    const knotGeo = new THREE.TorusKnotGeometry(0.55, 0.14, 72, 10, 2, 3);
    const knotMat = new THREE.MeshBasicMaterial({
      color: 0xff8f5a,
      wireframe: true,
      transparent: true,
      opacity: 0.3,
    });
    const knotMesh = new THREE.Mesh(knotGeo, knotMat);
    reactorGroup.add(knotMesh);

    // 3. Three orthogonal orbital gyroscope rings
    const ringConfigs = [
      { radius: 2.55, tube: 0.015, color: 0x38bdf8, opacity: 0.42, rx: 0.65, rz: 0.25 },
      { radius: 2.95, tube: 0.012, color: 0xff6b35, opacity: 0.36, rx: -0.78, rz: 0.5 },
      { radius: 3.35, tube: 0.01, color: 0x22c55e, opacity: 0.24, rx: 1.15, rz: -0.42 },
    ];
    const rings: Array<{ mesh: THREE.Mesh; geo: THREE.TorusGeometry; mat: THREE.MeshBasicMaterial }> = [];
    for (const cfg of ringConfigs) {
      const g = new THREE.TorusGeometry(cfg.radius, cfg.tube, 8, 96);
      const m = new THREE.MeshBasicMaterial({
        color: cfg.color,
        transparent: true,
        opacity: cfg.opacity,
      });
      const mesh = new THREE.Mesh(g, m);
      mesh.rotation.set(cfg.rx, 0, cfg.rz);
      reactorGroup.add(mesh);
      rings.push({ mesh, geo: g, mat: m });
    }

    // 4. Orbiting beacon satellites
    const satGeo = new THREE.IcosahedronGeometry(0.085, 0);
    const satMatCyan = new THREE.MeshBasicMaterial({ color: 0x7dd3fc });
    const satMatEmber = new THREE.MeshBasicMaterial({ color: 0xff8a5b });
    const sat1 = new THREE.Mesh(satGeo, satMatCyan);
    const sat2 = new THREE.Mesh(satGeo, satMatEmber);
    const sat3 = new THREE.Mesh(satGeo, satMatCyan);
    reactorGroup.add(sat1, sat2, sat3);

    // 5. Wave-displaced 3D cyber terrain floor
    const gridGeo = new THREE.PlaneGeometry(34, 24, 34, 24);
    gridGeo.rotateX(-Math.PI / 2);
    const baseGridY = new Float32Array(gridGeo.attributes.position.count);
    for (let i = 0; i < baseGridY.length; i++) {
      baseGridY[i] = gridGeo.attributes.position.getY(i);
    }
    const gridMat = new THREE.MeshBasicMaterial({
      color: 0x1e40af,
      wireframe: true,
      transparent: true,
      opacity: 0.16,
    });
    const terrainGrid = new THREE.Mesh(gridGeo, gridMat);
    terrainGrid.position.set(0, -2.55, -2.5);
    scene.add(terrainGrid);

    // 6. Volumetric floating telemetry particle field
    const ptsCount = 380;
    const positions = new Float32Array(ptsCount * 3);
    for (let i = 0; i < ptsCount; i++) {
      const radius = 3.2 + Math.random() * 11.5;
      const theta = Math.random() * Math.PI * 2;
      const ySpread = (Math.random() - 0.5) * 8.5;
      positions[i * 3] = Math.cos(theta) * radius;
      positions[i * 3 + 1] = ySpread;
      positions[i * 3 + 2] = Math.sin(theta) * radius - 1.5;
    }
    const ptsGeo = new THREE.BufferGeometry();
    ptsGeo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    const ptsMat = new THREE.PointsMaterial({
      color: 0x7dd3fc,
      size: 0.048,
      transparent: true,
      opacity: 0.52,
    });
    const nebulaPoints = new THREE.Points(ptsGeo, ptsMat);
    scene.add(nebulaPoints);

    let pointerX = 0;
    let pointerY = 0;
    let scrollRatio = 0;
    const onPointerMove = (e: PointerEvent) => {
      pointerX = (e.clientX / Math.max(1, window.innerWidth) - 0.5) * 0.7;
      pointerY = (e.clientY / Math.max(1, window.innerHeight) - 0.5) * 0.45;
    };
    const onScroll = () => {
      const maxScroll = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
      scrollRatio = Math.min(1, Math.max(0, window.scrollY / maxScroll));
    };
    const onResize = () => {
      if (!renderer) return;
      camera.aspect = window.innerWidth / window.innerHeight;
      camera.updateProjectionMatrix();
      renderer.setSize(window.innerWidth, window.innerHeight);
    };

    window.addEventListener('pointermove', onPointerMove, { passive: true });
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onResize, { passive: true });

    let hidden = document.hidden;
    const onVisibility = () => {
      hidden = document.hidden;
    };
    document.addEventListener('visibilitychange', onVisibility);

    let last = performance.now();
    let elapsed = 0;
    const targetGroupPos = new THREE.Vector3(2.0, 0.35, 0);
    const targetCamPos = new THREE.Vector3(0, 0.7, 7.6);

    const tick = (now: number) => {
      rafId = requestAnimationFrame(tick);
      if (hidden || !renderer) return;
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      elapsed += dt;

      // Smooth route-reactive 3D framing
      const mode = modeRef.current;
      if (mode === 'login') {
        targetGroupPos.set(window.innerWidth < 900 ? 0 : 1.75, 0.25, 0);
        targetCamPos.set(pointerX * 0.55, 0.4 - pointerY * 0.35, 6.75);
      } else if (mode === 'overview') {
        targetGroupPos.set(2.55, 0.65 - scrollRatio * 0.45, -1.1);
        targetCamPos.set(pointerX * 0.65, 0.9 - pointerY * 0.3, 8.2);
      } else if (mode === 'users') {
        targetGroupPos.set(-2.35, 0.55 - scrollRatio * 0.35, -1.4);
        targetCamPos.set(pointerX * 0.6, 0.85 - pointerY * 0.25, 8.5);
      } else {
        targetGroupPos.set(2.4, 0.45 - scrollRatio * 0.4, -0.8);
        targetCamPos.set(pointerX * 0.7, 0.65 - pointerY * 0.35, 7.3);
      }

      reactorGroup.position.lerp(targetGroupPos, 0.045);
      camera.position.lerp(targetCamPos, 0.05);
      camera.lookAt(reactorGroup.position.x * 0.32, 0, -0.4);

      // Kinetic rotations & subtle harmonic breath
      const pulse = 1 + Math.sin(elapsed * 1.4) * 0.03;
      outerCage.rotation.y += dt * 0.14;
      outerCage.rotation.x += dt * 0.05;
      outerCage.scale.setScalar(pulse);

      innerCore.rotation.y -= dt * 0.26;
      innerCore.rotation.z += dt * 0.13;
      knotMesh.rotation.x += dt * 0.32;
      knotMesh.rotation.y -= dt * 0.24;

      rings[0].mesh.rotation.y += dt * 0.34;
      rings[1].mesh.rotation.x -= dt * 0.28;
      rings[2].mesh.rotation.z += dt * 0.21;

      sat1.position.set(
        Math.cos(elapsed * 0.95) * 2.55,
        Math.sin(elapsed * 0.95) * 1.35,
        Math.sin(elapsed * 0.95) * 1.85,
      );
      sat2.position.set(
        Math.sin(-elapsed * 0.72 + 2.1) * 2.95,
        Math.cos(-elapsed * 0.72 + 2.1) * 2.05,
        Math.cos(elapsed * 0.72) * 1.15,
      );
      sat3.position.set(
        Math.cos(elapsed * 0.52 + 4.0) * 3.35,
        Math.sin(elapsed * 0.52) * 0.95,
        Math.sin(elapsed * 0.52 + 4.0) * 3.1,
      );

      // Undulate 3D cyber-grid waves
      const gPos = gridGeo.attributes.position as THREE.BufferAttribute;
      for (let i = 0; i < gPos.count; i++) {
        const vx = gPos.getX(i);
        const vz = gPos.getZ(i);
        const wave =
          Math.sin(vx * 0.38 + elapsed * 1.4) * 0.24 +
          Math.cos(vz * 0.42 + elapsed * 1.1) * 0.2;
        gPos.setY(i, baseGridY[i] + wave);
      }
      gPos.needsUpdate = true;

      nebulaPoints.rotation.y += dt * 0.032;

      renderer.render(scene, camera);
    };
    rafId = requestAnimationFrame(tick);

    return () => {
      cancelAnimationFrame(rafId);
      window.removeEventListener('pointermove', onPointerMove);
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onResize);
      document.removeEventListener('visibilitychange', onVisibility);
      outerGeo.dispose();
      outerWireGeo.dispose();
      outerWireMat.dispose();
      innerGeo.dispose();
      innerWireGeo.dispose();
      innerMat.dispose();
      knotGeo.dispose();
      knotMat.dispose();
      for (const r of rings) {
        r.geo.dispose();
        r.mat.dispose();
      }
      satGeo.dispose();
      satMatCyan.dispose();
      satMatEmber.dispose();
      gridGeo.dispose();
      gridMat.dispose();
      ptsGeo.dispose();
      ptsMat.dispose();
      renderer?.dispose();
      if (renderer && renderer.domElement.parentNode === host) {
        host.removeChild(renderer.domElement);
      }
    };
  }, []);

  return (
    <>
      <div ref={hostRef} className="orb-bg" aria-hidden="true" />
      <div className="hud-scanlines" aria-hidden="true" />
    </>
  );
}
