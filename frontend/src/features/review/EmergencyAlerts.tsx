import { useMutation, useQuery } from '@tanstack/react-query';
import { Siren } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api, type ReviewCase } from '../../api';
import { useAuth } from '../../app/auth';
import { useNames } from '../../components/catalogue';
import { ErrorNote } from '../../components/ui';
import { useLang } from '../../i18n';

export const ESCALATE_AFTER_MIN = 5;

export const isOverdue = (c: ReviewCase, now: number) =>
  c.urgency === 'emergency' && !c.acknowledgedAt && now - Date.parse(c.createdAt) > ESCALATE_AFTER_MIN * 60_000;

/** Unanswered emergencies, shown on every staff page. Seeing one counts only after someone presses the button. */
export function EmergencyAlerts() {
  const { t, pick, time } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const [now, setNow] = useState(Date.now());
  useEffect(() => { const timer = setInterval(() => setNow(Date.now()), 15_000); return () => clearInterval(timer); }, []);
  const cases = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  const ack = useMutation({ mutationFn: api.acknowledgeCase });
  const open = cases.data?.filter((c) => c.urgency === 'emergency' && !c.acknowledgedAt) ?? [];
  if (!open.length) return <ErrorNote error={cases.error} />;
  return (
    <div className="nabd-emergency rounded-4 p-3 mb-4" role="alert">
      <strong className="d-flex align-items-center gap-2"><Siren size={20} aria-hidden />{t('Emergency cases waiting for a response')}</strong>
      <ul className="list-unstyled mb-0">
        {open.map((c) => (
          <li key={c.id} className="d-flex flex-wrap align-items-center gap-2 mt-2">
            <span className="flex-grow-1">{pick(c.patientNameEn, c.patientNameAr)} · {names.specialty(c.specialtyKey)} · {time(c.createdAt)}{isOverdue(c, now) && <span className="badge text-bg-light ms-2">{t('No response for over {{n}} minutes', { n: ESCALATE_AFTER_MIN })}</span>}</span>
            <button type="button" className="btn btn-sm btn-light" disabled={ack.isPending} onClick={() => ack.mutate(c.id)}>{t('I’m responding')}</button>
            {user?.role === 'Doctor' && <Link className="btn btn-sm btn-outline-light" to={`/doctor/review/${c.id}`}>{t('Open case')}</Link>}
          </li>
        ))}
      </ul>
      <ErrorNote error={ack.error} />
    </div>
  );
}
