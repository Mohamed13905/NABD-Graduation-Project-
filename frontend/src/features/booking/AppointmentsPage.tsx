import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Camera } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import type { Appointment } from '../../api';
import { physioService } from '../../services/physioService';
import { useNames } from '../../components/catalogue';
import { Btn, btn, Card, ErrorNote, Load, Muted, Page, Tag, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { bookingService } from '../../services/bookingService';
import { queueService } from '../../services/queueService';
import { onBookingChanged } from '../../services/signalrService';
import { SlotSelects } from './SlotPicker';

function Upcoming({ a }: { a: Appointment }) {
  const { t, day, time } = useLang();
  const names = useNames();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const [editing, setEditing] = useState(false);
  const changed = () => qc.invalidateQueries({ queryKey: ['my-appointments'] });
  const move = useMutation({ mutationFn: (at: string) => bookingService.reschedule(a, at), onSuccess: () => { setEditing(false); toast(t('Rescheduled')); void changed(); } });
  const cancel = useMutation({ mutationFn: () => bookingService.cancel(a.id), onSuccess: () => { toast(t('Appointment cancelled')); void changed(); } });
  // A number in the live queue, from one hour before the visit.
  const checkIn = useMutation({ mutationFn: () => queueService.checkIn(a.id), onSuccess: () => void navigate('/queue') });
  const today = new Date(a.startsAt).toDateString() === new Date().toDateString();
  return (
    <div className="tw-border-b tw-py-2 tw-text-sm">
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2">
        <span><b>{names.doctor(a.doctorId)}</b> · {day(a.startsAt)} · {time(a.startsAt)}</span>
        <span className="tw-flex tw-gap-1">
          {today && <Btn k="g" cls="!tw-px-3 !tw-py-1" disabled={checkIn.isPending} onClick={() => checkIn.mutate()}>{t('Check in')}</Btn>}
          <Btn k="o" cls="!tw-px-3 !tw-py-1" aria-expanded={editing} onClick={() => setEditing(!editing)}>{t('Reschedule')}</Btn>
          <Btn k="d" cls="!tw-px-3 !tw-py-1" disabled={cancel.isPending} onClick={() => cancel.mutate()}>{t('Cancel')}</Btn>
        </span>
      </div>
      <ErrorNote error={move.error ?? cancel.error ?? checkIn.error} />
      {editing && <SlotSelects doctorId={a.doctorId} branchId={a.branchId} busy={move.isPending} onSave={(at) => move.mutate(at)} />}
    </div>
  );
}

/** The only patient link to the exercise camera. The server opens it after a physical therapy booking. */
function ExerciseEntry() {
  const { t } = useLang();
  const access = useQuery({ queryKey: ['physio-access'], queryFn: physioService.access });
  if (!access.data) return null;
  return (
    <div className="tw-mb-4 tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3 tw-rounded-2xl tw-bg-brand-soft tw-p-5 tw-text-[#444444]">
      <div><div className="tw-font-medium">{t('AI camera exercise assistant')}</div><div className="tw-text-sm">{t('Perform your prescribed exercises with real-time form correction.')}</div></div>
      <Link className={btn()} to="/physio"><Camera size={16} aria-hidden />{t('Open assistant')}</Link>
    </div>
  );
}

export function AppointmentsPage() {
  const { t, dayMonth, time } = useLang();
  const names = useNames();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['my-appointments'], queryFn: bookingService.mine });
  // Confirmed payments and changes by the clinic arrive live.
  useEffect(() => onBookingChanged(() => {
    void qc.invalidateQueries({ queryKey: ['my-appointments'] });
    void qc.invalidateQueries({ queryKey: ['physio-access'] });
  }), [qc]);
  const now = new Date().toISOString();
  return (
    <Page name={t('My Appointments')}>
      <ExerciseEntry />
      <Load q={q}>
        {(all) => {
          const next = all.filter((a) => a.status === 'Confirmed' && a.startsAt > now);
          const past = all.filter((a) => !next.includes(a)).reverse();
          return (
            <div className="tw-grid tw-gap-4 md:tw-grid-cols-2">
              <Card>
                <div className="tw-mb-2 tw-font-medium">{t('Upcoming appointments')}</div>
                {!next.length && <Muted>{t('No upcoming appointments.')}</Muted>}
                {next.map((a) => <Upcoming key={a.id} a={a} />)}
              </Card>
              <Card>
                <div className="tw-mb-2 tw-font-medium">{t('Past appointments')}</div>
                {past.map((a) => <div key={a.id} className="tw-flex tw-justify-between tw-border-b tw-py-2 tw-text-sm"><span>{names.doctor(a.doctorId)}</span>{a.status === 'Cancelled' ? <Tag c="tw-bg-[#E0575B]/20">{t('Cancelled')}</Tag> : <span className="tw-text-slate-500">{dayMonth(a.startsAt)} · {time(a.startsAt)}</span>}</div>)}
              </Card>
            </div>
          );
        }}
      </Load>
    </Page>
  );
}
