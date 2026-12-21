import { X } from 'lucide-react';
import type { ReactNode } from 'react';
import { useNavigate } from 'react-router-dom';
import { useClinic } from '../../components/catalogue';
import { Overlay } from '../../components/ui';
import { useLang } from '../../i18n';

/** The booking window, with its progress steps. Opens over the home page. */
export function BookingFrame({ step, children, after }: { step: number; children: ReactNode; after?: ReactNode }) {
  const { t, pick } = useLang();
  const clinic = useClinic().data;
  const navigate = useNavigate();
  const close = () => void navigate('/');
  const steps = [t('Specialty'), t('Branch'), t('Doctor'), t('Date & Time'), t('Payment'), t('Done')];
  return (
    <Overlay label={t('Book Appointment')} onClose={close} keepOpen className="tw-z-40 tw-items-center tw-bg-black/50 tw-p-4">
      <div className="tw-max-h-full tw-w-full tw-max-w-lg tw-overflow-y-auto tw-rounded-2xl tw-bg-white tw-p-5">
        <div className="tw-mb-3 tw-flex tw-items-center tw-justify-between"><div className="tw-font-medium">{t('Book Appointment')} · {clinic ? pick(clinic.nameEn, clinic.nameAr) : t('NABD Medical Center')}</div><button type="button" aria-label={t('Close')} onClick={close}><X size={18} /></button></div>
        <div className="tw-mb-4 tw-flex tw-gap-1">{steps.map((x, i) => <div key={x} aria-current={i === step ? 'step' : undefined} className={`tw-flex-1 tw-rounded-full tw-py-1 tw-text-center tw-text-[10px] tw-font-medium ${i <= step ? 'tw-bg-[#0B8FAC] tw-text-white' : 'tw-bg-[#D2EBE7] tw-text-slate-400'}`}>{x}</div>)}</div>
        <div className="tw-space-y-2">{children}</div>
        {after}
      </div>
    </Overlay>
  );
}
