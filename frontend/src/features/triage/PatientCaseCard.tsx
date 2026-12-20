import { Link } from 'react-router-dom';
import type { PatientCase } from '../../api';
import { btn } from '../../components/ui';
import { useLang } from '../../i18n';

export const isWaiting = (c: PatientCase) => c.state === 'PendingReview' || c.state === 'InReview';

/** What a patient may know about a case. Shows only what the API releases. */
export function PatientCaseCard({ c }: { c: PatientCase }) {
  const { t } = useLang();
  if (isWaiting(c) && c.isEmergency) return <div className="tw-rounded-xl tw-bg-[#E0575B]/10 tw-p-3 tw-text-sm tw-text-[#E0575B]">{t('If you feel unwell now, do not wait for a reply. Call 123.')}</div>;
  if (isWaiting(c)) return <div className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-3 tw-text-sm">{t('Case sent. It will appear in the doctor’s review queue; you’ll see results only after approval.')}</div>;
  const released = c.state === 'Approved' || c.state === 'ApprovedWithEdits';
  const status = released ? t('Approved by doctor') : c.state === 'AppointmentRequested' ? t('The doctor would like to see you') : t('Please book a visit or contact the clinic');
  return (
    <div className="tw-space-y-2 tw-rounded-xl tw-bg-[#D2EBE7] tw-p-3 tw-text-sm tw-text-[#444444]">
      <div className="tw-font-medium">{status}</div>
      {c.releasedText && <p className="prewrap" dir="auto">{c.releasedText}</p>}
      {!released && <Link className={btn('p', '!tw-py-1.5 tw-text-xs')} to={`/book?specialty=${c.specialtyKey}`}>{t('Book Appointment')}</Link>}
    </div>
  );
}
