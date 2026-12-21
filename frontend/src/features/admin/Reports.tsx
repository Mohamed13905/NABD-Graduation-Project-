import { useQuery } from '@tanstack/react-query';
import type { DayStats } from '../../api';
import { Card, Load } from '../../components/ui';
import { useLang } from '../../i18n';
import { adminService } from '../../services/adminService';
import { LineChart } from './LineChart';
import { Stats, type Range } from './range';

const useStats = (r: Range) => useQuery({ queryKey: ['stats', r.from, r.to], queryFn: () => adminService.stats(r.from, r.to) });
const sum = (days: DayStats[], k: 'total' | 'attended' | 'noShow' | 'revenue') => days.reduce((n, d) => n + d[k], 0);
const short = (n: number) => (n >= 1000 ? `${(n / 1000).toFixed(1)}k` : String(n));

export function Revenue({ range }: { range: Range }) {
  const { t, money } = useLang();
  return (
    <Load q={useStats(range)}>
      {(days) => {
        const revenue = sum(days, 'revenue');
        const title = t('Revenue trend');
        return (
          <>
            <Stats items={[[t('Total revenue'), money(revenue)], [t('Paid visits'), sum(days, 'attended')], [t('Average per day'), Math.round(revenue / Math.max(days.length, 1)).toLocaleString('en-US')]]} />
            <Card><div className="tw-mb-2 tw-font-medium">{title}</div><LineChart label={title} points={days.map((d) => ({ x: d.date, y: d.revenue }))} format={short} /></Card>
          </>
        );
      }}
    </Load>
  );
}

export function NoShow({ range }: { range: Range }) {
  const { t } = useLang();
  return (
    <Load q={useStats(range)}>
      {(days) => {
        const [total, attended, missed] = [sum(days, 'total'), sum(days, 'attended'), sum(days, 'noShow')];
        const weeks = Array.from({ length: Math.ceil(days.length / 7) }, (_, i) => days.slice(i * 7, i * 7 + 7)).map((w) => ({ from: w[0].date, a: sum(w, 'attended'), m: sum(w, 'noShow') }));
        const max = Math.max(...weeks.map((w) => w.a + w.m), 1);
        return (
          <>
            <Stats items={[[t('No-show rate'), `${(total ? (missed / total) * 100 : 0).toFixed(1)}%`], [t('Attended'), attended], [t('Missed'), missed]]} />
            <Card>
              <div className="tw-mb-2 tw-flex tw-items-center tw-justify-between tw-font-medium">{t('Attended vs missed (weekly)')}<span className="tw-flex tw-gap-3 tw-text-xs tw-font-normal"><span className="tw-flex tw-items-center tw-gap-1"><i className="tw-h-2 tw-w-2 tw-rounded-full tw-bg-brand" />{t('Attended')}</span><span className="tw-flex tw-items-center tw-gap-1"><i className="tw-h-2 tw-w-2 tw-rounded-full tw-bg-[#E0575B]" />{t('Missed')}</span></span></div>
              <div className="tw-flex tw-h-48 tw-items-end tw-gap-3">
                {weeks.map((w) => <div key={w.from} className="tw-flex tw-flex-1 tw-flex-col tw-items-center tw-gap-1" title={`${w.a} / ${w.m}`}><div className="tw-flex tw-w-full tw-flex-col tw-justify-end" style={{ height: 160 }}><div className="tw-w-full tw-bg-[#E0575B]" style={{ height: `${(w.m / max) * 100}%` }} /><div className="tw-w-full tw-rounded-t tw-bg-brand" style={{ height: `${(w.a / max) * 100}%` }} /></div><span className="tw-text-[10px] tw-text-slate-500">{w.from.slice(5)}</span></div>)}
              </div>
            </Card>
          </>
        );
      }}
    </Load>
  );
}
