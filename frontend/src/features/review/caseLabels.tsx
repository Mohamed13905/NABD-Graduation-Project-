import type { CaseState, Urgency } from '../../api';
import { tk, useLang } from '../../i18n';

const STATE: Record<CaseState, [string, string]> = {
  PendingReview: [tk('Awaiting review'), 'text-bg-warning'],
  InReview: [tk('In review'), 'text-bg-info'],
  Approved: [tk('Approved'), 'text-bg-success'],
  ApprovedWithEdits: [tk('Approved with edits'), 'text-bg-success'],
  AppointmentRequested: [tk('Visit requested'), 'text-bg-primary'],
  Rejected: [tk('Not released'), 'text-bg-secondary'],
};
const URGENCY: Record<Urgency, [string, string]> = {
  emergency: [tk('Emergency'), 'text-bg-danger'],
  urgent: [tk('Urgent'), 'text-bg-warning'],
  routine: [tk('Routine'), 'text-bg-light border'],
};

export function StateBadge({ state }: { state: CaseState }) {
  const { t } = useLang();
  return <span className={`badge rounded-pill ${STATE[state][1]}`}>{t(STATE[state][0])}</span>;
}
export function UrgencyBadge({ urgency }: { urgency: Urgency }) {
  const { t } = useLang();
  return <span className={`badge rounded-pill ${URGENCY[urgency][1]}`}>{t(URGENCY[urgency][0])}</span>;
}
