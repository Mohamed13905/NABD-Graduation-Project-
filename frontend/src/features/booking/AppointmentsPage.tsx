import { useMutation, useQuery } from '@tanstack/react-query';
import { Camera } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api, type Appointment } from '../../api';
import { useNames } from '../../components/catalogue';
import { Btn, btn, Card, ErrorNote, Load, Muted, Page, Tag, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { SlotSelects } from './SlotPicker';

function Upcoming({ a }: { a: Appointment }) {
  const { t, day, time } = useLang();
  const names = useNames();
  const [editing, setEditing] = useState(false);
  const move = useMutation({ mutationFn: (at: string) => api.reschedule(a.id, at), onSuccess: () => { setEditing(false); toast(t('Rescheduled')); } });
  const cancel = useMutation({ mutationFn: () => api.cancelAppointment(a.id), onSuccess: () => toast(t('Appointment cancelled')) });
  return (
    <div className="tw-border-b tw-py-2 tw-text-sm">
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2">
        <span><b>{names.doctor(a.doctorId)}</b> · {day(a.startsAt)} · {time(a.startsAt)}</span>
        <span className="tw-flex tw-gap-1">
          <Btn k="o" cls="!tw-px-3 !tw-py-1" aria-expanded={editing} onClick={() => setEditing(!editing)}>{t('Reschedule')}</Btn>
          <Btn k="d" cls="!tw-px-3 !tw-py-1" disabled={cancel.isPending} onClick={() => cancel.mutate()}>{t('Cancel')}</Btn>
        </span>
      </div>
      <ErrorNote error={move.error ?? cancel.error} />
      {editing && <SlotSelects doctorId={a.doctorId} busy={move.isPending} onSave={(at) => move.mutate(at)} />}
    </div>
  );
}

/** The only patient link to the exercise camera. The server opens it after a physical therapy booking. */
function ExerciseEntry() {
  const { t } = useLang();
  const access = useQuery({ queryKey: ['physio-access'], queryFn: api.hasPhysioAccess });
  if (!access.data) return null;
  return (
    <div className="tw-mb-4 tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3 tw-rounded-2xl tw-bg-[#D2EBE7] tw-p-5 tw-text-[#444444]">
      <div><div className="tw-font-medium">{t('AI camera exercise assistant')}</div><div className="tw-text-sm">{t('Perform your prescribed exercises with real-time form correction.')}</div></div>
      <Link className={btn()} to="/physio"><Camera size={16} aria-hidden />{t('Open assistant')}</Link>
    </div>
  );
}

export function AppointmentsPage() {
  const { t, dayMonth, time } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['my-appointments'], queryFn: api.myAppointments });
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
