import { useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import type { AppointmentStatus } from '../../api';
import { localDate } from '../../api/mock/slots';
import { useNames } from '../../components/catalogue';
import { Card, Load, Muted, Tag } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { bookingService } from '../../services/bookingService';
import { Stats, type Range } from './range';

const SHOWN = 40;
const STATUS: Record<AppointmentStatus, [string, string]> = {
  Attended: [tk('Attended'), 'tw-bg-[#2FB67C]/20'],
  NoShow: [tk('No-show'), 'tw-bg-[#E0575B]/20'],
  Cancelled: [tk('Cancelled'), 'tw-bg-[#F2A93B]/30'],
  Confirmed: [tk('Confirmed'), 'tw-bg-[#0B8FAC]/20'],
  Held: [tk('Held'), 'tw-bg-[#0B8FAC]/20'],
};

export function AdminAppointments({ range }: { range: Range }) {
  const { t, pick, time } = useLang();
  const names = useNames();
  const [search, setSearch] = useState('');
  const [status, setStatus] = useState<AppointmentStatus | ''>('');
  const q = useQuery({ queryKey: ['admin-appointments', range.from, range.to], queryFn: () => bookingService.staffList(range.from, range.to) });
  const s = search.trim().toLowerCase();
  const filters: [AppointmentStatus | '', string][] = [['', t('All')], ['Attended', t('Attended')], ['NoShow', pick('No-show', 'لم يحضر')], ['Cancelled', t('Cancelled')]];
  const find = t('Search patient or doctor…');
  return (
    <Load q={q}>
      {(all) => {
        const list = all.filter((a) => (!status || a.status === status) && `${a.patientNameEn} ${a.patientNameAr} ${names.doctor(a.doctorId)}`.toLowerCase().includes(s)).sort((a, b) => b.startsAt.localeCompare(a.startsAt));
        return (
          <>
            <Stats items={[[t('Total appointments'), all.length], [t('Attended'), all.filter((a) => a.status === 'Attended').length], [t('New online bookings'), all.filter((a) => a.status === 'Confirmed').length]]} />
            <div className="tw-flex tw-flex-wrap tw-gap-2">
              <input value={search} onChange={(e) => setSearch(e.target.value)} aria-label={find} placeholder={find} className="tw-min-w-[220px] tw-flex-1 tw-rounded-xl tw-border tw-p-2.5 tw-text-sm" />
              <div className="tw-flex tw-flex-wrap tw-gap-1">{filters.map(([k, label]) => <button key={k} type="button" aria-pressed={status === k} onClick={() => setStatus(k)} className={`tw-rounded-full tw-border tw-px-3 tw-py-2 tw-text-xs ${status === k ? 'tw-border-[#0B8FAC] tw-bg-[#0B8FAC] tw-text-white' : ''}`}>{label}</button>)}</div>
            </div>
            <Card cls="tw-overflow-x-auto">
              <table className="tw-w-full tw-text-sm">
                <thead className="tw-text-xs tw-text-slate-500"><tr>{[t('Date'), t('Time'), pick('Patient', 'المريض'), t('Doctor'), t('Status')].map((h) => <th key={h} className="tw-text-start">{h}</th>)}</tr></thead>
                <tbody>{list.slice(0, SHOWN).map((a) => <tr key={a.id} className="tw-border-t"><td className="tw-py-2">{localDate(new Date(a.startsAt))}</td><td>{time(a.startsAt)}</td><td>{pick(a.patientNameEn, a.patientNameAr)}</td><td>{names.doctor(a.doctorId)}</td><td><Tag c={STATUS[a.status][1]}>{t(STATUS[a.status][0])}</Tag></td></tr>)}</tbody>
              </table>
              {!list.length && <Muted>{t('No appointments match.')}</Muted>}
              {list.length > SHOWN && <div className="tw-pt-2 tw-text-xs tw-text-slate-500">{t('Showing the latest 40 of ')}{list.length}</div>}
            </Card>
          </>
        );
      }}
    </Load>
  );
}
