import { Printer } from 'lucide-react';
import { useState } from 'react';
import type { Visit } from '../../api';
import { useNames } from '../../components/catalogue';
import { useLang } from '../../i18n';

/** One visit with its prescription. Printing hides the rest of the page. */
export function Prescription({ visit, patientName }: { visit: Visit; patientName: string }) {
  const { t, pick, date } = useLang();
  const names = useNames();
  const [printing, setPrinting] = useState(false);
  const print = () => {
    setPrinting(true);
    // Wait for the print class to be applied before the dialog opens.
    setTimeout(() => { window.print(); setPrinting(false); }, 50);
  };
  const medFields = (m: Visit['medications'][number]) => [
    [t('Dosage'), m.dosage], [t('Frequency'), m.frequency], [t('Duration'), m.duration], [t('Instructions'), m.instructions],
  ].filter(([, v]) => v);
  return (
    <article className={`rx p-3 ${printing ? 'rx-print' : ''}`}>
      <div className="d-flex flex-wrap justify-content-between gap-2 border-bottom pb-2 mb-2">
        <div><strong>{t('Nabd Medical Center')}</strong><div className="small text-body-secondary">{names.doctor(visit.doctorId)}</div></div>
        <div className="small text-end">{patientName}<br />{date(visit.date)}</div>
      </div>
      <p className="mb-2"><strong>{t('Diagnosis')}:</strong> <span dir="auto">{pick(visit.diagnosisEn, visit.diagnosisAr)}</span></p>
      {visit.medications.length > 0 && (
        <ul className="ps-3 mb-2">
          {visit.medications.map((m, i) => (
            <li key={i} className="mb-1"><strong dir="auto">{m.name}</strong><div className="small">{medFields(m).map(([k, v]) => `${k}: ${v}`).join(' · ')}</div></li>
          ))}
        </ul>
      )}
      {visit.tests.length > 0 && (
        <div className="mb-2"><strong>{t('Requested labs & radiology')}</strong><ul className="ps-3 mb-0">{visit.tests.map((x, i) => <li key={i}>{x.name} ({x.kind === 'lab' ? t('Lab test') : t('Radiology')})</li>)}</ul></div>
      )}
      {visit.notes && <p className="small mb-2 prewrap" dir="auto">{visit.notes}</p>}
      <button type="button" className="btn btn-sm btn-outline-primary no-print" onClick={print}><Printer size={15} aria-hidden /> {t('Print')}</button>
    </article>
  );
}
