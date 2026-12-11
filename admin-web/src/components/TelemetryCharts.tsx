import { useEffect, useId, useMemo, useState } from 'react';
import type {
  ConsistencyHeatmapDay,
  PrTimelineItem,
  StrengthProgressionExercise,
} from '../api';

export function AnimatedMetric({
  value,
  suffix = '',
  decimals = 0,
}: {
  value: number;
  suffix?: string;
  decimals?: number;
}) {
  const [display, setDisplay] = useState(value);

  useEffect(() => {
    const startVal = 0;
    const endVal = Number(value) || 0;
    const duration = 620;
    const startTime = performance.now();
    let raf = 0;

    const tick = (now: number) => {
      const progress = Math.min(1, (now - startTime) / duration);
      const eased = 1 - Math.pow(1 - progress, 3);
      setDisplay(startVal + (endVal - startVal) * eased);
      if (progress < 1) {
        raf = window.requestAnimationFrame(tick);
      }
    };
    raf = window.requestAnimationFrame(tick);
    return () => window.cancelAnimationFrame(raf);
  }, [value]);

  const formatted =
    decimals > 0 ? display.toFixed(decimals) : Math.round(display).toLocaleString();

  return (
    <span>
      {formatted}
      {suffix ? <span style={{ fontSize: '0.6em', opacity: 0.78, marginLeft: 4 }}>{suffix}</span> : null}
    </span>
  );
}

export function SparkAreaChart({
  data,
  color = '#ff6b35',
  height = 178,
  valueSuffix = '',
  emptyLabel = 'No activity recorded in this window yet.',
}: {
  data: Array<{ label: string; value: number; meta?: string }>;
  color?: string;
  height?: number;
  valueSuffix?: string;
  emptyLabel?: string;
}) {
  const [hoverIdx, setHoverIdx] = useState<number | null>(null);
  const gradId = useId().replace(/:/g, '');

  if (data.length === 0) {
    return (
      <div className="chart-empty-box" style={{ height }}>
        {emptyLabel}
      </div>
    );
  }

  const w = 640;
  const h = height;
  const padX = 28;
  const padY = 20;
  const maxV = Math.max(...data.map((d) => d.value), 1);

  const coords = data.map((d, i) => {
    const x =
      data.length === 1
        ? w / 2
        : padX + (i / (data.length - 1)) * (w - padX * 2);
    const y = h - padY - (d.value / maxV) * (h - padY * 2);
    return { x, y, ...d };
  });

  const linePath = coords
    .map((p, i) => `${i === 0 ? 'M' : 'L'} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`)
    .join(' ');
  const areaPath =
    coords.length === 1
      ? ''
      : `${linePath} L ${coords[coords.length - 1].x.toFixed(1)} ${(h - padY).toFixed(1)} L ${coords[0].x.toFixed(1)} ${(h - padY).toFixed(1)} Z`;

  const active = hoverIdx !== null ? coords[hoverIdx] : coords[coords.length - 1];

  return (
    <div style={{ position: 'relative' }}>
      {active && (
        <div className="chart-hover-pill">
          <span className="text-muted">{active.label}: </span>
          <strong style={{ color }}>
            {Math.round(active.value).toLocaleString()}
            {valueSuffix}
          </strong>
          {active.meta ? <span className="text-muted"> · {active.meta}</span> : null}
        </div>
      )}
      <svg viewBox={`0 0 ${w} ${h}`} style={{ width: '100%', height: 'auto', display: 'block' }}>
        <defs>
          <linearGradient id={`area-${gradId}`} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor={color} stopOpacity="0.34" />
            <stop offset="100%" stopColor={color} stopOpacity="0.02" />
          </linearGradient>
        </defs>

        {[0.25, 0.5, 0.75].map((ratio) => {
          const y = padY + ratio * (h - padY * 2);
          return (
            <line
              key={ratio}
              x1={padX}
              x2={w - padX}
              y1={y}
              y2={y}
              stroke="rgba(148, 163, 184, 0.16)"
              strokeDasharray="4 4"
            />
          );
        })}

        {areaPath && <path d={areaPath} fill={`url(#area-${gradId})`} />}
        {coords.length > 1 && (
          <path d={linePath} fill="none" stroke={color} strokeWidth="2.8" strokeLinecap="round" strokeLinejoin="round" />
        )}

        {coords.map((p, idx) => (
          <g
            key={`${p.label}-${idx}`}
            onMouseEnter={() => setHoverIdx(idx)}
            onMouseLeave={() => setHoverIdx(null)}
            style={{ cursor: 'pointer' }}
          >
            <circle cx={p.x} cy={p.y} r="14" fill="transparent" />
            <circle
              cx={p.x}
              cy={p.y}
              r={hoverIdx === idx ? 5.2 : coords.length <= 16 ? 3.5 : 2.2}
              fill={color}
              stroke="#080d1a"
              strokeWidth="1.5"
            />
          </g>
        ))}

        {coords.length > 0 && (
          <>
            <text x={padX} y={h - 4} fill="currentColor" opacity="0.55" fontSize="11">
              {coords[0].label}
            </text>
            {coords.length > 2 && (
              <text x={w / 2} y={h - 4} textAnchor="middle" fill="currentColor" opacity="0.55" fontSize="11">
                {coords[Math.floor(coords.length / 2)].label}
              </text>
            )}
            <text x={w - padX} y={h - 4} textAnchor="end" fill="currentColor" opacity="0.55" fontSize="11">
              {coords[coords.length - 1].label}
            </text>
          </>
        )}
      </svg>
    </div>
  );
}

export function BarComparisonChart({
  data,
  color = '#ff6b35',
  secondaryColor = '#38bdf8',
  height = 190,
  valueSuffix = '',
  emptyLabel = 'No comparison data in selected window.',
}: {
  data: Array<{ label: string; value: number; meta?: string; secondaryValue?: number }>;
  color?: string;
  secondaryColor?: string;
  height?: number;
  valueSuffix?: string;
  emptyLabel?: string;
}) {
  const [hoverIdx, setHoverIdx] = useState<number | null>(null);
  const gradId = useId().replace(/:/g, '');

  if (data.length === 0) {
    return (
      <div className="chart-empty-box" style={{ height }}>
        {emptyLabel}
      </div>
    );
  }

  const w = 640;
  const h = height;
  const padX = 24;
  const padTop = 20;
  const padBottom = 26;
  const maxVal = Math.max(...data.map((d) => d.value), 1);
  const slotW = (w - padX * 2) / Math.max(data.length, 1);
  const barW = Math.min(38, Math.max(10, slotW * 0.58));
  const active = hoverIdx !== null ? data[hoverIdx] : data[data.length - 1];

  return (
    <div style={{ position: 'relative' }}>
      {active && (
        <div className="chart-hover-pill">
          <span className="text-muted">{active.label}: </span>
          <strong style={{ color }}>
            {Math.round(active.value).toLocaleString()}
            {valueSuffix}
          </strong>
          {active.meta ? <span className="text-muted"> · {active.meta}</span> : null}
        </div>
      )}
      <svg viewBox={`0 0 ${w} ${h}`} style={{ width: '100%', height: 'auto', display: 'block' }}>
        <defs>
          <linearGradient id={`bar-${gradId}`} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor={color} />
            <stop offset="100%" stopColor={secondaryColor} stopOpacity="0.82" />
          </linearGradient>
        </defs>
        {[0.25, 0.5, 0.75].map((ratio) => {
          const y = padTop + ratio * (h - padTop - padBottom);
          return (
            <line
              key={ratio}
              x1={padX}
              x2={w - padX}
              y1={y}
              y2={y}
              stroke="rgba(148, 163, 184, 0.14)"
              strokeDasharray="3 4"
            />
          );
        })}

        {data.map((d, idx) => {
          const x = padX + idx * slotW + (slotW - barW) / 2;
          const barH = Math.max(4, (d.value / maxVal) * (h - padTop - padBottom));
          const y = h - padBottom - barH;
          const showLabel =
            data.length <= 10 ||
            idx === 0 ||
            idx === data.length - 1 ||
            idx % Math.ceil(data.length / 6) === 0;
          return (
            <g
              key={`${d.label}-${idx}`}
              onMouseEnter={() => setHoverIdx(idx)}
              onMouseLeave={() => setHoverIdx(null)}
              style={{ cursor: 'pointer' }}
            >
              <rect
                x={x}
                y={y}
                width={barW}
                height={barH}
                rx={5}
                fill={`url(#bar-${gradId})`}
                opacity={hoverIdx === null || hoverIdx === idx ? 1 : 0.45}
              />
              {showLabel && (
                <text
                  x={x + barW / 2}
                  y={h - 6}
                  textAnchor="middle"
                  fontSize="10"
                  fill="currentColor"
                  opacity="0.65"
                >
                  {d.label.length > 9 ? `${d.label.slice(0, 8)}..` : d.label}
                </text>
              )}
            </g>
          );
        })}
      </svg>
    </div>
  );
}

export function ConsistencyHeatmap({
  days,
}: {
  days: ConsistencyHeatmapDay[];
}) {
  const [hovered, setHovered] = useState<ConsistencyHeatmapDay | null>(null);

  const cells = useMemo(() => {
    const map = new Map<string, ConsistencyHeatmapDay>();
    for (const d of days) map.set(d.dateKey, d);

    const end = new Date();
    const out: Array<{ dateKey: string; entry: ConsistencyHeatmapDay | null }> = [];
    for (let i = 83; i >= 0; i--) {
      const dt = new Date(end.getTime() - i * 86400 * 1000);
      const dk = `${dt.getUTCFullYear()}-${String(dt.getUTCMonth() + 1).padStart(2, '0')}-${String(
        dt.getUTCDate(),
      ).padStart(2, '0')}`;
      out.push({ dateKey: dk, entry: map.get(dk) || null });
    }
    return out;
  }, [days]);

  const maxVol = Math.max(...days.map((d) => d.volumeKg || 0), 1);

  if (days.length === 0) {
    return (
      <div className="chart-empty-box" style={{ height: 120 }}>
        No completed workout days recorded yet to map workout consistency.
      </div>
    );
  }

  return (
    <div>
      <div className="heatmap-grid-12w">
        {cells.map((cell) => {
          const entry = cell.entry;
          const intensity = !entry
            ? 0
            : Math.min(1, Math.max(0.28, (entry.volumeKg || 0) / maxVol + entry.workouts * 0.2));
          const bg = !entry
            ? 'rgba(148, 163, 184, 0.14)'
            : intensity > 0.72
            ? '#ef233c'
            : intensity > 0.48
            ? '#ff6b35'
            : '#f59e0b';
          return (
            <button
              key={cell.dateKey}
              type="button"
              className="heatmap-cell"
              style={{ background: bg }}
              onMouseEnter={() => setHovered(entry)}
              onFocus={() => setHovered(entry)}
              title={
                entry
                  ? `${cell.dateKey}: ${entry.workouts} session(s), ${entry.completedSets} sets, ${entry.volumeKg.toLocaleString()} kg`
                  : `${cell.dateKey}: Rest day`
              }
            />
          );
        })}
      </div>
      <div className="heatmap-footer">
        <span className="text-xs text-muted">
          {hovered
            ? `${hovered.dateKey} · ${hovered.workouts} workout · ${hovered.completedSets} sets · ${hovered.volumeKg.toLocaleString()} kg`
            : `${days.length} active training day(s) in last 12 weeks`}
        </span>
        <div className="heatmap-legend">
          <span className="text-xs text-muted">Rest</span>
          <span className="heatmap-dot" style={{ background: 'rgba(148, 163, 184, 0.14)' }} />
          <span className="heatmap-dot" style={{ background: '#f59e0b' }} />
          <span className="heatmap-dot" style={{ background: '#ff6b35' }} />
          <span className="heatmap-dot" style={{ background: '#ef233c' }} />
          <span className="text-xs text-muted">High Load</span>
        </div>
      </div>
    </div>
  );
}

export function ExerciseStrengthChart({
  exercises,
}: {
  exercises: StrengthProgressionExercise[];
}) {
  const [selectedName, setSelectedName] = useState<string>(
    exercises[0]?.exerciseName || '',
  );
  const [metricMode, setMetricMode] = useState<'e1rm' | 'weight'>('e1rm');

  const activeEx =
    exercises.find((e) => e.exerciseName === selectedName) || exercises[0] || null;

  useEffect(() => {
    if (exercises.length > 0 && !exercises.some((e) => e.exerciseName === selectedName)) {
      setSelectedName(exercises[0].exerciseName);
    }
  }, [exercises, selectedName]);

  if (!activeEx) {
    return (
      <div className="chart-empty-box" style={{ height: 180 }}>
        Complete weighted or rep sets to compute strength progression and estimated 1RM curves.
      </div>
    );
  }

  const series = activeEx.points.map((pt) => ({
    label: pt.dateKey,
    value: metricMode === 'e1rm' ? pt.estOneRepMaxKg : pt.topWeightKg,
    meta: `Top ${pt.topWeightKg} kg × ${pt.reps} · Est 1RM ${pt.estOneRepMaxKg} kg`,
  }));

  return (
    <div>
      <div className="row-wrap" style={{ marginBottom: 12 }}>
        <select
          className="select"
          style={{ maxWidth: 260, padding: '7px 10px' }}
          value={activeEx.exerciseName}
          onChange={(e) => setSelectedName(e.target.value)}
        >
          {exercises.map((ex) => (
            <option key={ex.exerciseName} value={ex.exerciseName}>
              {ex.exerciseName} (1RM {ex.estimatedOneRepMaxKg} kg)
            </option>
          ))}
        </select>
        <div className="segment-group">
          <button
            type="button"
            className={`nav-pill ${metricMode === 'e1rm' ? 'active' : ''}`}
            onClick={() => setMetricMode('e1rm')}
          >
            Est. 1RM
          </button>
          <button
            type="button"
            className={`nav-pill ${metricMode === 'weight' ? 'active' : ''}`}
            onClick={() => setMetricMode('weight')}
          >
            Top Set kg
          </button>
        </div>
      </div>
      <SparkAreaChart
        data={series}
        color={metricMode === 'e1rm' ? '#ff6b35' : '#38bdf8'}
        valueSuffix=" kg"
        height={176}
      />
    </div>
  );
}

export function PrTimelineCard({ items }: { items: PrTimelineItem[] }) {
  if (items.length === 0) {
    return (
      <div className="chart-empty-box" style={{ height: 150 }}>
        No personal record breakthroughs detected yet in this window.
      </div>
    );
  }

  return (
    <div className="pr-timeline-list">
      {items.slice(0, 8).map((pr, idx) => (
        <div key={`${pr.exerciseName}-${pr.dateKey}-${idx}`} className="pr-timeline-row">
          <div className="pr-trophy-badge">PR</div>
          <div style={{ flex: 1 }}>
            <div style={{ fontWeight: 700, fontSize: 13 }}>{pr.exerciseName}</div>
            <div className="text-xs text-muted">{pr.dateKey}</div>
          </div>
          <span className="badge badge-active">{pr.valueLabel}</span>
        </div>
      ))}
    </div>
  );
}
