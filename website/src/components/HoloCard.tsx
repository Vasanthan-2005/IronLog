import React, { CSSProperties, ReactNode, useRef, useState } from 'react';
import { motion } from 'framer-motion';

/**
 * Interactive 3D perspective card with subtle cursor-tracked tilt,
 * cosmic purple/cyan specular highlight, and smooth spring entrance.
 */
export const HoloCard = React.memo(function HoloCard({
  children,
  className = '',
  style,
  interactive = true,
  glow = false,
  onClick,
}: {
  children: ReactNode;
  className?: string;
  style?: CSSProperties;
  interactive?: boolean;
  glow?: boolean;
  onClick?: () => void;
}) {
  const cardRef = useRef<HTMLDivElement | null>(null);
  const [tilt, setTilt] = useState({ rx: 0, ry: 0, gx: 50, gy: 50, active: false });

  const handleMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!interactive || e.pointerType !== 'mouse') return;
    const el = cardRef.current;
    if (!el) return;
    const rect = el.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    const px = (e.clientX - rect.left) / rect.width;
    const py = (e.clientY - rect.top) / rect.height;
    setTilt({
      rx: (0.5 - py) * 4.4,
      ry: (px - 0.5) * 5.2,
      gx: px * 100,
      gy: py * 100,
      active: true,
    });
  };

  const handleLeave = () => {
    if (tilt.active) {
      setTilt({ rx: 0, ry: 0, gx: 50, gy: 50, active: false });
    }
  };

  const glowBg = tilt.active
    ? `radial-gradient(340px circle at ${tilt.gx.toFixed(1)}% ${tilt.gy.toFixed(1)}%, rgba(139, 92, 246, 0.16), rgba(56, 189, 248, 0.08) 45%, transparent 74%)`
    : undefined;

  return (
    <motion.div
      ref={cardRef}
      onPointerMove={handleMove}
      onPointerLeave={handleLeave}
      onClick={onClick}
      whileHover={interactive ? { y: -2 } : undefined}
      transition={{ type: 'spring', stiffness: 280, damping: 24 }}
      className={`glass-card ${glow ? 'glass-card-glow' : ''} ${className}`}
      style={{
        transform:
          interactive && tilt.active
            ? `perspective(1050px) rotateX(${tilt.rx.toFixed(2)}deg) rotateY(${tilt.ry.toFixed(2)}deg)`
            : undefined,
        backgroundImage: glowBg,
        ...style,
      }}
    >
      {children}
    </motion.div>
  );
});
