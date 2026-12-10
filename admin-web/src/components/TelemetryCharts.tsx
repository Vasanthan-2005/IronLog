import { useEffect, useState } from 'react';
import { HoloCard } from './HoloCard';

export function AnimatedMetric({
  value,
  suffix = '',
}: {
  value: number;
  suffix?: string;
}) {
  const [shown, setShown] = useState(0);

  useEffect(() => {
    const start = performance.now();
    const target = Number.isFinite(value) ? value : 0;
    let raf = 0;
    const step = (now: number) => {
      const t = Math.min(1, (now - start) / 520);
      const eased = 1 - Math.pow(1 - t, 3);
      setShown(Math.round(target * eased));
      if (t < 1) raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => cancelAnimationFrame(raf);
  }, [value]);

  return (
    <span>
      {shown.toLocaleString()}
      {suffix}
    </span>
  );
}

export interface SeriesPoint {
  label: string;
  value: number;
  subLabel?: string;
}

export function SparkAreaChart({
  title,
  subtitle,
  points,
  accentColor = '#ff6b35',
  unit = '',
}: {
  title: string;
  subtitle: string;
  points: SeriesPoint[];
  accentColor?: string;
  unit?: string;
}) {
  const [hoverIdx, setHoverIdx] = useState<number | null>(null);
  const w = 520;
  const h = 170;
  const padX = 24;
  const padY = 22;
  const maxVal = Math.max(1, ...points.map((p) => p.value));
  const stepX =
    points.length <= 1 ? 0 : (w - padX * 2) / Math.max(1, points.length - 1);

  const coords = points.map((p, i) => {
    const x = points.length === 1 ? w / 2 : padX + i * stepX;
    const y = h - padY - (p.value / maxVal) * (h - padY * 2);
    return { x, y, ...p };
  });

  const linePath = coords
    .map((c, i) => `${i === 0 ? 'M' : 'L'} ${c.x.toFixed(1)} ${c.y.toFixed(1)}`)
    .join(' ');
  const areaPath =
    coords.length === 0
      ? ''
      : `${linePath} L ${coords[coords.length - 1].x.toFixed(1)} ${h - padY} L ${coords[0].x.toFixed(1)} ${h - padY} Z`;

  const gradId = `grad-${title.replace(/[^a-z0-9]/gi, '')}`;
  const glowId = `glow-${title.replace(/[^a-z0-9]/gi, '')}`;
  const hovered = hoverIdx != null ? coords[hoverIdx] : null;

  return (
    <HoloCard corners style={{ padding: 20 }}>
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'baseline',
          marginBottom: 12,
        }}
      >
        <div>
          <div style={{ fontWeight: 700, fontSize: 15, letterSpacing: '0.02em' }}>
            {title}
          </div>
          <div style={{ color: 'var(--text-secondary)', fontSize: 12 }}>
            {subtitle}
          </div>
        </div>
        {hovered ? (
          <div
            style={{
              fontSize: 12.5,
              fontWeight: 800,
              color: accentColor,
              fontVariantNumeric: 'tabular-nums',
            }}
          >
            {hovered.label}: {hovered.value.toLocaleString()}
            {unit}
          </div>
        ) : null}
      </div>

      {points.length === 0 ? (
        <div
          style={{
            height: 155,
            display: 'grid',
            placeItems: 'center',
            color: 'var(--text-muted)',
            fontSize: 13,
          }}
        >
          No telemetry points in selected window
        </div>
      ) : (
        <svg viewBox={`0 0 ${w} ${h}`} style={{ width: '100%', height: 'auto' }}>
          <defs>
            <linearGradient id={gradId} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor={accentColor} stopOpacity="0.4" />
              <stop offset="100%" stopColor={accentColor} stopOpacity="0.02" />
            </linearGradient>
            <filter id={glowId} x="-20%" y="-20%" width="140%" height="140%">
              <feGaussianBlur stdDeviation="3" result="blur" />
              <feMerge>
                <feMergeNode in="blur" />
                <feMergeNode in="SourceGraphic" />
              </feMerge>
            </filter>
          </defs>
          {[0.25, 0.5, 0.75, 1].map((frac) => {
            const gy = h - padY - frac * (h - padY * 2);
            return (
              <line
                key={frac}
                x1={padX}
                y1={gy}
                x2={w - padX}
                y2={gy}
                stroke="rgba(56,189,248,0.14)"
                strokeDasharray="3 4"
              />
            );
          })}
          {areaPath && <path d={areaPath} fill={`url(#${gradId})`} />}
          {linePath && (
            <path
              d={linePath}
              fill="none"
              stroke={accentColor}
              strokeWidth="2.8"
              strokeLinecap="round"
              strokeLinejoin="round"
              filter={`url(#${glowId})`}
            />
          )}
          {coords.map((c, idx) => (
            <g key={`${c.label}-${idx}`}>
              <circle
                cx={c.x}
                cy={c.y}
                r={hoverIdx === idx ? 5.5 : 3}
                fill={hoverIdx === idx ? '#fff' : accentColor}
                stroke={accentColor}
                strokeWidth="2"
              />
              <circle
                cx={c.x}
                cy={c.y}
                r="14"
                fill="transparent"
                onMouseEnter={() => setHoverIdx(idx)}
                onMouseLeave={() => setHoverIdx(null)}
              />
              {(idx === 0 ||
                idx === coords.length - 1 ||
                idx % Math.max(1, Math.floor(coords.length / 5)) === 0) && (
                <text
                  x={c.x}
                  y={h - 4}
                  textAnchor="middle"
                  fontSize="10"
                  fill="rgba(148,163,184,0.8)"
                >
                  {c.label}
                </text>
              )}
            </g>
          ))}
        </svg>
      )}
    </HoloCard>
  );
}
