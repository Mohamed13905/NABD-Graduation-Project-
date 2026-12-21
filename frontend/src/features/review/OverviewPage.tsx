import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect } from 'react';
import { addDays, localDate } from '../../api/mock/slots';
import { useAuth } from '../../app/auth';
import { useDoctors, useNames } from '../../components/catalogue';
import { Card, Load, Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { PatientLink } from '../records/PatientDrawer';
import { isOpen, REVIEWS } from './ReviewPages';
import { bookingService } from '../../services/bookingService';
import { doctorReviewService } from '../../services/doctorReviewService';
import { queueService } from '../../services/queueService';
import { onBookingChanged } from '../../services/signalrService';
import { useLiveQueue } from '../queue/QueuePages';

/** "Dr. Name – Specialty", shown above the overview and the review list. */
export function DoctorHeading() {
  const { user } = useAuth();
  const names = useNames();
  const doctor = useDoctors().data?.find((d) => d.id === user?.doctorId);
  return <h1 className="tw-text-lg tw-font-medium">{names.doctor(user?.doctorId ?? '')} – {names.specialty(doctor?.specialtyKey ?? null)}</h1>;
}

export function OverviewPage() {
  const { t, pick, day, time } = useLang();
  const qc = useQueryClient();
  // New, moved and cancelled visits arrive live.
  useEffect(() => onBookingChanged(() => void qc.invalidateQueries({ queryKey: ['doctor-appointments'] })), [qc]);
  const appointments = useQuery({ queryKey: ['doctor-appointments'], queryFn: () => bookingService.staffList(localDate(addDays(new Date(), -7)), localDate(addDays(new Date(), 45))) });
  const cases = useQuery({ queryKey: REVIEWS, queryFn: doctorReviewService.list });
  const queue = useQuery({ queryKey: ['doctor-queue'], queryFn: queueService.doctorQueue });
  useLiveQueue(['doctor-queue']);
  const now = new Date();
  return (
    <div className="tw-space-y-4">
      <DoctorHeading />
      <Load q={appointments}>
        {(all) => {
          const today = all.filter((a) => new Date(a.startsAt).toDateString() === now.toDateString() && a.status !== 'Cancelled').sort((a, b) => a.startsAt.localeCompare(b.startsAt));
          const stats: [string, number | undefined][] = [
            [t('Today’s patients'), today.length],
            [t('Waiting in queue'), queue.data?.filter((x) => x.status === 'Waiting').length],
            [t('AI drafts to review'), cases.data?.filter(isOpen).length],
          ];
          return (
            <>
              <div className="tw-grid tw-gap-3 sm:tw-grid-cols-3">{stats.map(([label, n]) => <Card key={label}><div className="tw-text-xs tw-text-slate-500">{label}</div><div className="tw-text-2xl tw-font-medium">{n ?? '—'}</div></Card>)}</div>
              <Card>
                <div className="tw-mb-2 tw-font-medium">{t('Today’s Appointments')} · {day(now.toISOString())}</div>
                {!today.length && <Muted>{t('No appointments today.')}</Muted>}
                {today.map((a) => <div key={a.id} className="tw-flex tw-items-center tw-justify-between tw-border-b tw-py-2 tw-text-sm"><span><b>{time(a.startsAt)}</b> · <PatientLink id={a.patientId} nameEn={a.patientNameEn} nameAr={a.patientNameAr} /></span><span className="tw-text-xs tw-text-slate-500">{a.noteEn ? pick(a.noteEn, a.noteAr ?? a.noteEn) : t('New booking')}</span></div>)}
              </Card>
            </>
          );
        }}
      </Load>
    </div>
  );
}
