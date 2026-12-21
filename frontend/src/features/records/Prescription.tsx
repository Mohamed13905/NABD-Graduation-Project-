import { FlaskConical, ScanLine } from 'lucide-react';
import { useState } from 'react';
import type { Visit } from '../../api';
import { useClinic, useNames } from '../../components/catalogue';
import { useLang } from '../../i18n';
import { ageOf } from './age';

/** Printed-style prescription for one visit. Printing hides the rest of the page. */
export function Prescription({ visit, name, dob, printable }: { visit: Visit; name: string; dob: string; printable?: boolean }) {
  const { t, date, pick } = useLang();
  const names = useNames();
  const clinic = useClinic().data;
  const [printing, setPrinting] = useState(false);
  const print = () => {
    setPrinting(true);
    // Wait for the print class to be applied before the dialog opens.
    setTimeout(() => { window.print(); setPrinting(false); }, 150);
  };
  return (
    <article className={`${printing ? 'rx-print ' : ''}tw-rounded-2xl tw-border-2 tw-border-dashed tw-border-[#444444]/40 tw-bg-white tw-text-[#444444] tw-shadow-sm`}>
      <div className="tw-space-y-3 tw-border-b-2 tw-border-dashed tw-border-[#444444]/40 tw-p-5">
        <div className="tw-flex tw-items-center tw-justify-between tw-gap-3"><span className="tw-font-medium">{clinic ? pick(clinic.nameEn, clinic.nameAr) : t('NABD Medical Center')}</span><span className="tw-font-medium">{names.doctor(visit.doctorId)}</span></div>
        <div className="tw-flex tw-items-center tw-justify-between tw-gap-3"><span>{t('Patient: ')}{name}</span><span>{t('Age: ')}{ageOf(dob)} {t('years')}</span></div>
        <div className="tw-text-xs tw-text-slate-500">{date(visit.date)}</div>
      </div>
      <div className="tw-space-y-4 tw-p-5">
        {visit.medications.map((m, i) => (
          <div key={i} className="tw-flex tw-flex-wrap tw-items-start tw-justify-between tw-gap-x-6 tw-gap-y-1 tw-text-sm">
            <span className="tw-font-medium">{t('Medication: ')}{m.name}</span>
            <span className="tw-text-slate-600">{t('Dosage: ')}{m.dosage || '—'} — {t('Frequency: ')}{m.frequency || '—'} — {t('Duration: ')}{m.duration || '—'}{m.instructions && ` (${m.instructions})`}</span>
          </div>
        ))}
        {visit.tests.length > 0 && (
          <div className="tw-border-t tw-border-dashed tw-border-[#444444]/30 tw-pt-3">
            <div className="tw-mb-2 tw-text-sm tw-font-medium">{t('Requested Labs & Radiology')}</div>
            <div className="tw-space-y-1.5">{visit.tests.map((x, i) => <div key={i} className="tw-flex tw-items-center tw-gap-2 tw-text-sm"><span className="tw-text-brand">{x.kind === 'lab' ? <FlaskConical size={16} aria-hidden /> : <ScanLine size={16} aria-hidden />}</span><span>{x.name}</span><span className="tw-text-xs tw-text-slate-500">({x.kind === 'lab' ? t('Lab test') : t('Radiology')})</span></div>)}</div>
          </div>
        )}
        {visit.notes && <div className="prewrap tw-border-t tw-border-dashed tw-border-[#444444]/30 tw-pt-3 tw-text-xs tw-text-slate-500">{t('Doctor notes: ')}{visit.notes}</div>}
      </div>
      {printable && <div className="tw-flex tw-justify-center tw-pb-6 print:tw-hidden"><button type="button" onClick={print} className="tw-rounded-full tw-bg-brand tw-px-10 tw-py-3 tw-text-white tw-transition hover:tw-bg-brand-deep">طباعة الروشتة / Print</button></div>}
    </article>
  );
}
