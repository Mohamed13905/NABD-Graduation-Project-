import { useState } from 'react';
import { Muted } from '../../components/ui';
import { useLang } from '../../i18n';

const [W, H, P] = [640, 220, 36];

/** The original revenue line: one point per day, with a value shown on hover. */
export function LineChart({ points, label, format }: { points: { x: string; y: number }[]; label: string; format: (n: number) => string }) {
  const { t } = useLang();
  const [hover, setHover] = useState<number | null>(null);
  if (!points.length) return <div className="tw-p-8 tw-text-center"><Muted>{t('No data in this range')}</Muted></div>;
  const last = points.length - 1;
  const max = Math.max(...points.map((p) => p.y), 1);
  const step = (W - P - 10) / Math.max(last, 1);
  const X = (i: number) => P + i * step;
  const Y = (v: number) => H - 24 - (v / max) * (H - 44);
  const line = points.map((p, i) => `${i ? 'L' : 'M'}${X(i)} ${Y(p.y)}`).join(' ');
  const move = (e: React.MouseEvent<SVGSVGElement>) => {
    const r = e.currentTarget.getBoundingClientRect();
    const x = ((e.clientX - r.left) / r.width) * W;
    setHover(Math.max(0, Math.min(last, Math.round((x - P) / step))));
  };
  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="tw-w-full" direction="ltr" role="img" aria-label={`${label}: ${points[0].x} – ${points[last].x}`} onMouseMove={move} onMouseLeave={() => setHover(null)}>
      {[0, 0.5, 1].map((k) => <g key={k}><line x1={P} x2={W - 10} y1={Y(max * k)} y2={Y(max * k)} stroke="#88888833" /><text x="2" y={Y(max * k) + 4} fontSize="10" fill="#888">{format(Math.round(max * k))}</text></g>)}
      <path d={`${line} L${X(last)} ${Y(0)} L${X(0)} ${Y(0)}Z`} fill="rgb(var(--nabd-primary) / 0.13)" />
      <path d={line} fill="none" stroke="rgb(var(--nabd-primary))" strokeWidth="2.5" />
      {[...new Set([0, Math.floor(points.length / 2), last])].map((i) => <text key={i} x={X(i)} y={H - 6} fontSize="10" fill="#888" textAnchor="middle">{points[i].x.slice(5)}</text>)}
      {hover !== null && points[hover] && <g><line x1={X(hover)} x2={X(hover)} y1="8" y2={H - 24} stroke="rgb(var(--nabd-primary) / 0.4)" /><circle cx={X(hover)} cy={Y(points[hover].y)} r="5" fill="rgb(var(--nabd-primary))" /><text x={X(hover)} y="14" fontSize="11" fill="rgb(var(--nabd-primary))" textAnchor="middle">{points[hover].x} · {format(points[hover].y)}</text></g>}
    </svg>
  );
}
