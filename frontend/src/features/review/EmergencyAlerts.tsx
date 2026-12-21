import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { TriangleAlert } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { useAuth } from '../../app/auth';
import { useNames } from '../../components/catalogue';
import { ErrorNote } from '../../components/ui';
import { useLang } from '../../i18n';
import { emergencyService, type Emergency } from '../../services/emergencyService';
import { onReviewQueueChanged } from '../../services/signalrService';

export const ESCALATE_AFTER_MIN = 5;

export const isOverdue = (e: Emergency, now: number) =>
  !e.acknowledgedAt && (!!e.escalatedAt || now - Date.parse(e.raisedAt) > ESCALATE_AFTER_MIN * 60_000);

export const EMERGENCIES = ['emergencies'];

/** Emergencies this user may see, kept current live. Stops listening when the screen closes. */
export function useEmergencies() {
  const qc = useQueryClient();
  useEffect(() => onReviewQueueChanged(() => void qc.invalidateQueries({ queryKey: EMERGENCIES })), [qc]);
  return useQuery({ queryKey: EMERGENCIES, queryFn: emergencyService.list });
}

/** Unanswered emergencies, shown on every staff page. Seeing one counts only after someone presses the button. */
export function EmergencyAlerts() {
  const { t, pick, time } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const [now, setNow] = useState(Date.now());
  useEffect(() => { const timer = setInterval(() => setNow(Date.now()), 15_000); return () => clearInterval(timer); }, []);
  const qc = useQueryClient();
  const cases = useEmergencies();
  const ack = useMutation({ mutationFn: emergencyService.acknowledge, onSuccess: () => qc.invalidateQueries({ queryKey: EMERGENCIES }) });
  const open = cases.data?.filter((c) => !c.acknowledgedAt) ?? [];
  if (!open.length) return <ErrorNote error={cases.error} />;
  return (
    <div className="tw-mb-4 tw-space-y-2 tw-rounded-2xl tw-bg-[#E0575B] tw-p-4 tw-text-sm tw-text-white" role="alert">
      <div className="tw-flex tw-items-center tw-gap-2 tw-font-medium"><TriangleAlert size={18} aria-hidden />{t('Emergency cases waiting for a response')}</div>
      {open.map((c) => (
        <div key={c.conversationId} className="tw-flex tw-flex-wrap tw-items-center tw-gap-2 tw-border-t tw-border-white/25 tw-pt-2">
          <span className="tw-flex-1">{pick(c.patientNameEn, c.patientNameAr)} · {names.specialty(c.specialtyKey)} · {time(c.raisedAt)}{isOverdue(c, now) && <span className="tw-ms-2 tw-rounded-full tw-bg-white tw-px-2 tw-py-0.5 tw-text-[11px] tw-text-[#E0575B]">{t('No response for over {{n}} minutes', { n: ESCALATE_AFTER_MIN })}</span>}</span>
          <button type="button" className="tw-rounded-full tw-bg-white tw-px-3 tw-py-1 tw-text-xs tw-text-[#E0575B]" disabled={ack.isPending} onClick={() => ack.mutate(c.conversationId)}>{t('I’m responding')}</button>
          {user?.role === 'Doctor' && <Link className="tw-rounded-full tw-border tw-border-white/70 tw-px-3 tw-py-1 tw-text-xs" to={`/doctor/review/${c.conversationId}`}>{t('Open case')}</Link>}
        </div>
      ))}
      <ErrorNote error={ack.error} />
    </div>
  );
}
