import { useMutation, useQuery } from '@tanstack/react-query';
import { useState, type FormEvent } from 'react';
import { api } from '../../api';
import { Card, Empty, ErrorNote, Load, PageTitle, Stat, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { DayChart } from './DayChart';
import { RangePicker, useRange } from './range';

export function AnalyticsPage() {
  const { t, dayShort, money } = useLang();
  const range = useRange(13, 0);
  const q = useQuery({ queryKey: ['stats', range.from, range.to], queryFn: () => api.stats(range.from, range.to) });
  return (
    <>
      <PageTitle>{t('Analytics')}</PageTitle>
      <div className="d-flex flex-wrap gap-3 mb-4"><RangePicker {...range} /></div>
      <Load q={q}>
        {(days) => {
          if (!days.length) return <Card><Empty>{t('No appointments in this period.')}</Empty></Card>;
          const sum = (k: 'total' | 'attended' | 'noShow' | 'revenue') => days.reduce((n, d) => n + d[k], 0);
          const seen = sum('attended') + sum('noShow');
          const dates = days.map((d) => d.date);
          return (
            <div className="d-flex flex-column gap-4">
              <div className="row row-cols-1 row-cols-sm-3 g-3">
                <div className="col"><Stat label={t('Total appointments')} value={sum('total')} /></div>
                <div className="col"><Stat label={t('No-show rate')} value={seen ? `${Math.round((sum('noShow') / seen) * 100)}%` : '—'} /></div>
                <div className="col"><Stat label={t('Total revenue')} value={money(sum('revenue'))} /></div>
              </div>
              <Card title={t('Attended and missed, by day')}>
                <DayChart label={t('Attended and missed, by day')} days={dates} series={[{ label: t('Attended'), color: '#0b8fac', values: days.map((d) => d.attended) }, { label: t('No-show'), color: '#e0575b', values: days.map((d) => d.noShow) }]} />
              </Card>
              <Card title={t('Revenue by day (EGP)')}>
                <DayChart label={t('Revenue by day (EGP)')} days={dates} format={(n) => n.toLocaleString('en-US')} series={[{ label: t('Revenue'), color: '#0b8fac', values: days.map((d) => d.revenue) }]} />
              </Card>
              <details>
                <summary className="mb-2">{t('Show the numbers as a table')}</summary>
                <Card>
                  <div className="scroll-x">
                    <table className="table table-sm mb-0">
                      <thead><tr><th>{t('Date')}</th><th>{t('Appointments')}</th><th>{t('Attended')}</th><th>{t('No-show')}</th><th>{t('Cancelled')}</th><th>{t('Revenue')}</th></tr></thead>
                      <tbody>{days.map((d) => <tr key={d.date}><td className="text-nowrap">{dayShort(d.date)}</td><td>{d.total}</td><td>{d.attended}</td><td>{d.noShow}</td><td>{d.cancelled}</td><td>{money(d.revenue)}</td></tr>)}</tbody>
                    </table>
                  </div>
                </Card>
              </details>
            </div>
          );
        }}
      </Load>
    </>
  );
}

function PowerBiForm({ saved }: { saved: string }) {
  const { t } = useLang();
  const [url, setUrl] = useState(saved);
  const save = useMutation({ mutationFn: () => api.setPowerBiUrl(url.trim()), onSuccess: () => toast(t('Saved')) });
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  return (
    <div className="d-flex flex-column gap-4">
      <Card>
        <form onSubmit={submit}>
          <label className="form-label" htmlFor="pbi">{t('Power BI embed link')}</label>
          <div className="d-flex gap-2"><input id="pbi" type="url" dir="ltr" className="form-control" placeholder="https://app.powerbi.com/…" value={url} onChange={(e) => setUrl(e.target.value)} /><button className="btn btn-primary" disabled={save.isPending}>{t('Save')}</button></div>
          <div className="mt-2"><ErrorNote error={save.error} /></div>
        </form>
      </Card>
      {saved ? <iframe title={t('Power BI')} src={saved} className="w-100 border rounded-4" style={{ height: '70vh' }} allowFullScreen referrerPolicy="no-referrer" /> : <Card><Empty>{t('No dashboard is set up yet.')}</Empty></Card>}
    </div>
  );
}

export function PowerBiPage() {
  const { t } = useLang();
  const q = useQuery({ queryKey: ['powerbi'], queryFn: api.powerBiUrl });
  return <><PageTitle>{t('Power BI')}</PageTitle><Load q={q}>{(saved) => <PowerBiForm saved={saved} />}</Load></>;
}
