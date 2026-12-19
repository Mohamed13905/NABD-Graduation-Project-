import { useState } from 'react';
import { useLang } from '../../i18n';

export interface Series { label: string; color: string; values: number[] }

/** Rounds up to 1, 2 or 5 times a power of ten, so axis labels stay readable. */
export function niceMax(v: number): number {
  if (v <= 4) return 4;
  const p = 10 ** Math.floor(Math.log10(v));
  return [1, 2, 4, 5, 10].map((m) => m * p).find((m) => m >= v) ?? v;
}

/** Vertical bars per day on one axis. Time runs left to right in both languages. */
export function DayChart({ days, series, format = String, label }: { days: string[]; series: Series[]; format?: (n: number) => string; label: string }) {
  const { dayShort } = useLang();
  const [hover, setHover] = useState<number | null>(null);
  const max = niceMax(Math.max(0, ...series.flatMap((s) => s.values)));
  const every = Math.ceil(days.length / 6);
  return (
    <figure className="mb-0" role="group" aria-label={label}>
      {series.length > 1 && (
        <figcaption className="d-flex flex-wrap gap-3 small mb-2">
          {series.map((s) => <span key={s.label} className="d-inline-flex align-items-center gap-2"><span className="rounded-1" style={{ width: 12, height: 12, background: s.color }} />{s.label}</span>)}
        </figcaption>
      )}
      <div className="day-chart" dir="ltr" onMouseLeave={() => setHover(null)}>
        <div className="day-axis" aria-hidden>{[1, 0.5, 0].map((f) => <span key={f}>{format(max * f)}</span>)}</div>
        <div className="day-plot">
          {days.map((d, i) => {
            const text = `${dayShort(d)}: ${series.map((s) => `${s.label} ${format(s.values[i])}`).join(', ')}`;
            return (
              <button key={d} type="button" className="day-col" aria-label={text} onMouseEnter={() => setHover(i)} onFocus={() => setHover(i)} onBlur={() => setHover(null)}>
                <span className="day-bars">{series.map((s) => <span key={s.label} style={{ height: `${(s.values[i] / max) * 100}%`, background: s.color }} />)}</span>
                <span className="day-label">{i % every === 0 ? dayShort(d).replace(/^[^ ]+ /, '') : ''}</span>
              </button>
            );
          })}
          {hover !== null && (
            <div className="day-tip" style={{ left: `${Math.min(85, Math.max(15, ((hover + 0.5) / days.length) * 100))}%` }} dir="auto">
              <strong>{dayShort(days[hover])}</strong>
              {series.map((s) => <div key={s.label}>{s.label}: {format(s.values[hover])}</div>)}
            </div>
          )}
        </div>
      </div>
    </figure>
  );
}
