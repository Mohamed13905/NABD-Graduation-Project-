import type { ConversationStatus } from '../api/types';
import { tk, useLang } from '../i18n';

/** One label per status, used by patients and doctors alike. */
export const STATUS_LABEL: Record<ConversationStatus, string> = {
  in_progress: tk('In progress'),
  pending_doctor_review: tk('Awaiting doctor review'),
  confirmed: tk('Confirmed by doctor'),
  edited: tk('Edited by doctor'),
  appointment_required: tk('Appointment required'),
  appointment_pending: tk('Appointment pending'),
  appointment_confirmed: tk('Appointment confirmed'),
};

const LOOK: Record<ConversationStatus, string> = {
  in_progress: 'bdg-in',
  pending_doctor_review: 'bdg-wait',
  confirmed: 'bdg-done',
  edited: 'bdg-done',
  appointment_required: 'bdg-wait',
  appointment_pending: 'bdg-in',
  appointment_confirmed: 'bdg-done',
};

export function StatusBadge({ status }: { status: ConversationStatus }) {
  const { t } = useLang();
  return <span className={`bdg ${LOOK[status]} tw-inline-flex tw-rounded-full tw-px-2.5 tw-py-0.5 tw-text-[11px] tw-font-medium`} data-status={status}>{t(STATUS_LABEL[status])}</span>;
}
