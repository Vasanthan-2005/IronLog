import { CSSProperties, ReactNode, useRef, useState } from 'react';

/**
 * Interactive CSS 3D perspective card with subtle cursor-tracked tilt and
 * holographic radial specular glow.
 */
export function HoloCard({
  children,
  className = '',
  style,
  interactive = true,
  corners = false,
}: {
  children: ReactNode;
  className?: string;
  style?: CSSProperties;
  interactive?: boolean;
  corners?: boolean;
}) {
  const cardRef = useRef<HTMLDivElement | null>(null);
  const [tilt, setTilt] = useState({ rx: 0, ry: 0, gx: 50, gy: 50, active: false });

  function handleMove(e: React.PointerEvent<HTMLDivElement>) {
    if (!interactive || e.pointerType !== 'mouse') return;
    const el = cardRef.current;
    if (!el) return;
    const rect = el.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    const px = (e.clientX - rect.left) / rect.width;
    const py = (e.clientY - rect.top) / rect.height;
    setTilt({
      rx: (0.5 - py) * 5.2,
      ry: (px - 0.5) * 6.4,
      gx: px * 100,
      gy: py * 100,
      active: true,
    });
  }

  function handleLeave() {
    if (tilt.active) {
      setTilt({ rx: 0, ry: 0, gx: 50, gy: 50, active: false });
    }
  }

  const transformStyle = interactive
    ? {
        transform: tilt.active
          ? `perspective(1100px) rotateX(${tilt.rx.toFixed(2)}deg) rotateY(${tilt.ry.toFixed(2)}deg) translateZ(6px)`
          : 'perspective(1100px) rotateX(0deg) rotateY(0deg) translateZ(0px)',
        backgroundImage: tilt.active
          ? `radial-gradient(360px circle at ${tilt.gx.toFixed(1)}% ${tilt.gy.toFixed(1)}%, rgba(56, 189, 248, 0.14), rgba(255, 107, 53, 0.06) 45%, transparent 72%)`
          : undefined,
      }
    : undefined;

  return (
    <div
      ref={cardRef}
      onPointerMove={handleMove}
      onPointerLeave={handleLeave}
      className={`glass-card ${corners ? 'holo-corners' : ''} ${className}`}
      style={{
        ...transformStyle,
        ...style,
      }}
    >
      {children}
    </div>
  );
}
