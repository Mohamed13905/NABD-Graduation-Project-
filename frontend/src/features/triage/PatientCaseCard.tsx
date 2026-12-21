import { Link } from 'react-router-dom';
import type { CaseState, PatientCase } from '../../api';
import { StatusBadge } from '../../components/conversationStatus';
import { btn } from '../../components/ui';
import { tk, useLang } from '../../i18n';

export const isWaiting = (c: PatientCase) => c.state === 'pending_doctor_review';

/** The patient's notice for each reviewed status. Matches the notification text word for word. */
const NOTICE: Record<Exclude<CaseState, 'pending_doctor_review'>, string> = {
  confirmed: tk('Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.'),
  edited: tk("Your conversation has been reviewed by the doctor. Please find the doctor's updated response below."),
  appointment_required: tk('After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. Please proceed to the appointment booking section to select a suitable date and time.'),
  appointment_pending: tk('Your appointment request was received. It is confirmed once the clinic confirms availability and payment.'),
  appointment_confirmed: tk('Your appointment is confirmed.'),
};

/**
 * A doctor's outcome as the patient sees it. `response` is what the server released:
 * the AI response when confirmed, and only the doctor's text when edited.
 */
export function ReviewOutcome({ status, response, specialtyKey, linkId }: { status: CaseState; response?: string; specialtyKey: string; linkId: string }) {
  const { t } = useLang();
  if (status === 'pending_doctor_review') return null;
  const reviewed = status === 'confirmed' || status === 'edited';
  return (
    <div className="tw-space-y-2 tw-rounded-xl tw-bg-brand-soft tw-p-3 tw-text-sm tw-text-[#444444]" data-status={status}>
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2"><span className="tw-font-medium">{t('Doctor’s review')}</span><StatusBadge status={status} /></div>
      <p>{t(NOTICE[status])}</p>
      {reviewed && response && (
        <div className="tw-rounded-lg tw-bg-white tw-p-3">
          <div className="tw-mb-1 tw-text-xs tw-text-slate-500">{status === 'edited' ? t('Doctor’s response') : t('Response confirmed by the doctor')}</div>
          <p className="prewrap" dir="auto">{response}</p>
        </div>
      )}
      {status === 'appointment_required' && <Link className={btn('p', '!tw-py-1.5 tw-text-xs')} to={`/book?specialty=${specialtyKey}&conversation=${linkId}`}>{t('Book Appointment')}</Link>}
      {(status === 'appointment_pending' || status === 'appointment_confirmed') && <Link className={btn('o', '!tw-py-1.5 tw-text-xs')} to="/appointments">{t('My Appointments')}</Link>}
    </div>
  );
}

/** What a patient may know about a case. Shows only what the API releases. */
export function PatientCaseCard({ c }: { c: PatientCase }) {
  const { t } = useLang();
  if (isWaiting(c) && c.isEmergency) return <div className="tw-rounded-xl tw-bg-[#E0575B]/10 tw-p-3 tw-text-sm tw-text-[#E0575B]">{t('If you feel unwell now, do not wait for a reply. Call 123.')}</div>;
  if (isWaiting(c)) return <div className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-3 tw-text-sm">{t('Case sent. It will appear in the doctor’s review queue; you’ll see results only after approval.')}</div>;
  return <ReviewOutcome status={c.state} response={c.releasedText} specialtyKey={c.specialtyKey} linkId={c.conversationId ?? c.id} />;
}
