import { Link } from 'react-router-dom';
import type { PatientCase } from '../../api';
import { useNames } from '../../components/catalogue';
import { tk, useLang } from '../../i18n';

const LABEL = {
  waiting: tk('Awaiting doctor'),
  released: tk('Reviewed by a doctor'),
  visit: tk('The doctor would like to see you'),
  closed: tk('Please book a visit or contact the clinic'),
};

const statusOf = (c: PatientCase): keyof typeof LABEL => {
  if (c.state === 'PendingReview' || c.state === 'InReview') return 'waiting';
  if (c.state === 'AppointmentRequested') return 'visit';
  return c.state === 'Rejected' ? 'closed' : 'released';
};

/** What a patient may know about a case. Shows only what the API releases. */
export function PatientCaseCard({ c }: { c: PatientCase }) {
  const { t, date } = useLang();
  const names = useNames();
  const status = statusOf(c);
  return (
    <article className="card nabd-card">
      <div className="card-body">
        <div className="d-flex flex-wrap justify-content-between gap-2">
          <strong>{names.specialty(c.specialtyKey)} · {c.kind === 'Upload' ? t('Uploaded study') : t('Triage case')}</strong>
          <span className="small text-body-secondary">{date(c.createdAt)}</span>
        </div>
        <div className="mt-1">{t(LABEL[status])}</div>
        {c.isEmergency && status === 'waiting' && <div className="alert alert-danger py-2 my-2">{t('If you feel unwell now, do not wait for a reply. Call 123.')}</div>}
        {c.releasedText && <p className="nabd-tint rounded-3 p-3 mt-2 mb-0 prewrap" dir="auto">{c.releasedText}</p>}
        {(status === 'visit' || status === 'closed') && <Link className="btn btn-sm btn-primary mt-2" to={`/book?specialty=${c.specialtyKey}`}>{t('Book an appointment')}</Link>}
      </div>
    </article>
  );
}
