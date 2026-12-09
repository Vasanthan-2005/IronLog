import { useEffect, useRef } from 'react';
import * as THREE from 'three';

/**
 * Lightweight GPU-accelerated 3D ambient neural mesh background.
 * Caps DPR at 1.5, pauses animation when tab is hidden, and uses low geometry complexity.
 */
export function IntelligenceOrbCanvas() {
  const hostRef = useRef<HTMLDivElement | null>(null);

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

    const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
    renderer.setPixelRatio(dpr);
    renderer.setSize(window.innerWidth, window.innerHeight);
    host.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(
      48,
      window.innerWidth / window.innerHeight,
      0.1,
      100,
    );
    camera.position.set(0, 0, 7.2);

    const group = new THREE.Group();
    group.position.set(2.1, 0.25, 0);
    scene.add(group);

    // Outer telemetry icosahedron wireframe
    const icoGeo = new THREE.IcosahedronGeometry(2.15, 2);
    const wireGeo = new THREE.WireframeGeometry(icoGeo);
    const wireMat = new THREE.LineBasicMaterial({
      color: 0x38bdf8,
      transparent: true,
      opacity: 0.16,
    });
    const wireMesh = new THREE.LineSegments(wireGeo, wireMat);
    group.add(wireMesh);

    // Inner ember energy core
    const innerGeo = new THREE.IcosahedronGeometry(1.15, 1);
    const innerWire = new THREE.WireframeGeometry(innerGeo);
    const innerMat = new THREE.LineBasicMaterial({
      color: 0xff6b35,
      transparent: true,
      opacity: 0.26,
    });
    const innerMesh = new THREE.LineSegments(innerWire, innerMat);
    group.add(innerMesh);

    // Orbital point ring
    const ptsCount = 96;
    const positions = new Float32Array(ptsCount * 3);
    for (let i = 0; i < ptsCount; i++) {
      const a = (i / ptsCount) * Math.PI * 2;
      const r = 2.75 + Math.sin(i * 3) * 0.18;
      positions[i * 3] = Math.cos(a) * r;
      positions[i * 3 + 1] = Math.sin(i * 2) * 0.35;
      positions[i * 3 + 2] = Math.sin(a) * r;
    }
    const ptsGeo = new THREE.BufferGeometry();
    ptsGeo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    const ptsMat = new THREE.PointsMaterial({
      color: 0xff9f68,
      size: 0.045,
      transparent: true,
      opacity: 0.55,
    });
    const ringPoints = new THREE.Points(ptsGeo, ptsMat);
    ringPoints.rotation.z = 0.22;
    group.add(ringPoints);

    let pointerX = 0;
    let pointerY = 0;
    const onPointerMove = (e: PointerEvent) => {
      pointerX = (e.clientX / window.innerWidth - 0.5) * 0.4;
      pointerY = (e.clientY / window.innerHeight - 0.5) * 0.25;
    };

    const onResize = () => {
      if (!renderer) return;
      camera.aspect = window.innerWidth / window.innerHeight;
      camera.updateProjectionMatrix();
      renderer.setSize(window.innerWidth, window.innerHeight);
    };

    window.addEventListener('pointermove', onPointerMove, { passive: true });
    window.addEventListener('resize', onResize, { passive: true });

    let hidden = document.hidden;
    const onVisibility = () => {
      hidden = document.hidden;
    };
    document.addEventListener('visibilitychange', onVisibility);

    let last = performance.now();
    const tick = (now: number) => {
      rafId = requestAnimationFrame(tick);
      if (hidden || !renderer) return;
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;

      wireMesh.rotation.y += dt * 0.11;
      wireMesh.rotation.x += (pointerY - wireMesh.rotation.x) * 0.04;
      innerMesh.rotation.y -= dt * 0.18;
      innerMesh.rotation.z += dt * 0.08;
      ringPoints.rotation.y += dt * 0.07;
      group.rotation.y += (pointerX - group.rotation.y) * 0.03;

      renderer.render(scene, camera);
    };
    rafId = requestAnimationFrame(tick);

    return () => {
      cancelAnimationFrame(rafId);
      window.removeEventListener('pointermove', onPointerMove);
      window.removeEventListener('resize', onResize);
      document.removeEventListener('visibilitychange', onVisibility);
      icoGeo.dispose();
      wireGeo.dispose();
      wireMat.dispose();
      innerGeo.dispose();
      innerWire.dispose();
      innerMat.dispose();
      ptsGeo.dispose();
      ptsMat.dispose();
      renderer?.dispose();
      if (renderer && renderer.domElement.parentNode === host) {
        host.removeChild(renderer.domElement);
      }
    };
  }, []);

  return <div ref={hostRef} className="orb-bg" aria-hidden="true" />;
}
