import { useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { api } from '../../api';
import { useNames } from '../../components/catalogue';
import { Card, Empty, Load, PageTitle, Stat } from '../../components/ui';
import { useLang } from '../../i18n';
import { APPOINTMENT_STATUS, StatusBadge } from '../booking/StatusBadge';
import { RangePicker, useRange } from './range';

const SHOWN = 40;

export function AdminAppointmentsPage() {
  const { t, pick, date, time, money } = useLang();
  const names = useNames();
  const range = useRange(7, 14);
  const [search, setSearch] = useState('');
  const [status, setStatus] = useState('');
  const q = useQuery({ queryKey: ['admin-appointments', range.from, range.to], queryFn: () => api.adminAppointments(range.from, range.to) });
  const s = search.trim().toLowerCase();
  return (
    <>
      <PageTitle>{t('Appointments and payments')}</PageTitle>
      <div className="d-flex flex-wrap align-items-end gap-3 mb-4">
        <RangePicker {...range} />
        <div><label className="form-label small mb-1" htmlFor="f-st">{t('Status')}</label><select id="f-st" className="form-select" value={status} onChange={(e) => setStatus(e.target.value)}><option value="">{t('All')}</option>{Object.entries(APPOINTMENT_STATUS).filter(([k]) => k !== 'Held').map(([k, [label]]) => <option key={k} value={k}>{t(label)}</option>)}</select></div>
        <div className="flex-grow-1"><label className="form-label small mb-1" htmlFor="f-q">{t('Search')}</label><input id="f-q" type="search" className="form-control" placeholder={t('Patient or doctor name')} value={search} onChange={(e) => setSearch(e.target.value)} /></div>
      </div>
      <Load q={q}>
        {(all) => {
          const list = all.filter((a) => (!status || a.status === status) && `${a.patientNameEn} ${a.patientNameAr} ${names.doctor(a.doctorId)}`.toLowerCase().includes(s));
          const paid = list.filter((a) => a.status !== 'Cancelled');
          return (
            <>
              <div className="row row-cols-1 row-cols-sm-3 g-3 mb-4">
                <div className="col"><Stat label={t('Appointments')} value={list.length} /></div>
                <div className="col"><Stat label={t('Collected payments')} value={money(paid.reduce((n, a) => n + a.fee, 0))} /></div>
                <div className="col"><Stat label={t('No-shows')} value={list.filter((a) => a.status === 'NoShow').length} /></div>
              </div>
              <Card>
                {list.length ? (
                  <div className="scroll-x">
                    <table className="table align-middle mb-0">
                      <thead><tr><th>{t('Patient')}</th><th>{t('Doctor')}</th><th>{t('Date')}</th><th>{t('Fee')}</th><th>{t('Status')}</th></tr></thead>
                      <tbody>{list.slice(0, SHOWN).map((a) => <tr key={a.id}><td>{pick(a.patientNameEn, a.patientNameAr)}</td><td>{names.doctor(a.doctorId)}</td><td className="text-nowrap">{date(a.startsAt)}<small className="d-block text-body-secondary">{time(a.startsAt)}</small></td><td className="text-nowrap">{money(a.fee)}</td><td><StatusBadge status={a.status} /></td></tr>)}</tbody>
                    </table>
                  </div>
                ) : <Empty>{t('No appointments match.')}</Empty>}
                {list.length > SHOWN && <p className="small text-body-secondary mt-2 mb-0">{t('Showing the latest {{shown}} of {{total}}. Narrow the dates or search.', { shown: SHOWN, total: list.length })}</p>}
              </Card>
            </>
          );
        }}
      </Load>
    </>
  );
}
