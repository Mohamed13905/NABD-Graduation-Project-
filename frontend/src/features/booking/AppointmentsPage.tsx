import { useMutation, useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api, type Appointment } from '../../api';
import { useNames } from '../../components/catalogue';
import { Card, ConfirmButton, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { SlotPicker } from './SlotPicker';
import { StatusBadge } from './StatusBadge';

function Upcoming({ a }: { a: Appointment }) {
  const { t, date, time } = useLang();
  const names = useNames();
  const [editing, setEditing] = useState(false);
  const [slot, setSlot] = useState<string | null>(null);
  const move = useMutation({
    mutationFn: (at: string) => api.reschedule(a.id, at),
    onSuccess: () => { setEditing(false); setSlot(null); toast(t('Appointment moved')); },
  });
  const cancel = useMutation({ mutationFn: () => api.cancelAppointment(a.id), onSuccess: () => toast(t('Appointment cancelled')) });
  return (
    <li className="list-group-item bg-transparent px-0 py-3">
      <div className="d-flex flex-wrap justify-content-between align-items-center gap-2">
        <div>
          <strong>{names.doctor(a.doctorId)}</strong>
          <div>{date(a.startsAt)} · {time(a.startsAt)}</div>
          <small className="text-body-secondary">{names.branch(a.branchId)}</small>
        </div>
        <div className="d-flex flex-wrap gap-2">
          <button type="button" className="btn btn-sm btn-outline-primary" aria-expanded={editing} onClick={() => setEditing(!editing)}>{t('Change time')}</button>
          <ConfirmButton label={t('Cancel appointment')} question={t('This frees your time for someone else. Contact the clinic about refunds.')} onConfirm={() => cancel.mutate()} />
        </div>
      </div>
      <ErrorNote error={move.error ?? cancel.error} />
      {editing && (
        <div className="border rounded-4 p-3 mt-3">
          <SlotPicker doctorId={a.doctorId} value={slot} onChange={setSlot} />
          <button type="button" className="btn btn-primary mt-3" disabled={!slot || move.isPending} onClick={() => slot && move.mutate(slot)}>{t('Save new time')}</button>
        </div>
      )}
    </li>
  );
}

export function AppointmentsPage() {
  const { t, date } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['my-appointments'], queryFn: api.myAppointments });
  const now = new Date().toISOString();
  return (
    <div className="container py-4">
      <div className="d-flex flex-wrap justify-content-between align-items-start gap-2">
        <PageTitle>{t('My appointments')}</PageTitle>
        <Link to="/book" className="btn btn-primary">{t('Book an appointment')}</Link>
      </div>
      <Load q={q}>
        {(all) => {
          const next = all.filter((a) => a.status === 'Confirmed' && a.startsAt > now);
          const past = all.filter((a) => !next.includes(a)).reverse();
          return (
            <div className="row g-4">
              <div className="col-lg-7">
                <Card title={t('Upcoming appointments')}>
                  {next.length ? <ul className="list-group list-group-flush">{next.map((a) => <Upcoming key={a.id} a={a} />)}</ul> : <Empty>{t('No upcoming appointments.')}</Empty>}
                </Card>
              </div>
              <div className="col-lg-5">
                <Card title={t('Past and cancelled')}>
                  {past.length ? (
                    <ul className="list-group list-group-flush">
                      {past.map((a) => (
                        <li key={a.id} className="list-group-item bg-transparent px-0 d-flex justify-content-between gap-2">
                          <span>{names.doctor(a.doctorId)}<small className="d-block text-body-secondary">{date(a.startsAt)}</small></span>
                          <span><StatusBadge status={a.status} /></span>
                        </li>
                      ))}
                    </ul>
                  ) : <Empty>{t('Nothing here yet.')}</Empty>}
                </Card>
              </div>
            </div>
          );
        }}
      </Load>
    </div>
  );
}
