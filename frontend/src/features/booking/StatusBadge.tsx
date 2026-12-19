import type { AppointmentStatus } from '../../api';
import { tk, useLang } from '../../i18n';

export const APPOINTMENT_STATUS: Record<AppointmentStatus, [string, string]> = {
  Held: [tk('Held'), 'text-bg-light border'],
  Confirmed: [tk('Confirmed'), 'text-bg-info'],
  Attended: [tk('Attended'), 'text-bg-success'],
  NoShow: [tk('No-show'), 'text-bg-danger'],
  Cancelled: [tk('Cancelled'), 'text-bg-secondary'],
};
export function StatusBadge({ status }: { status: AppointmentStatus }) {
  const { t } = useLang();
  return <span className={`badge rounded-pill ${APPOINTMENT_STATUS[status][1]}`}>{t(APPOINTMENT_STATUS[status][0])}</span>;
}
