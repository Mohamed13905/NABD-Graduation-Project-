import { useMutation, useQuery } from '@tanstack/react-query';
import { CreditCard, MapPin, ShieldCheck, Store, Wallet } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { api, type Appointment, type PaymentMethod } from '../../api';
import { useBranches, useDoctors, useNames, useSpecialties } from '../../components/catalogue';
import { Btn, ErrorNote, Load, Loading, Muted, Unavailable } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { BookingFrame } from './BookingFrame';
import { SlotPicker } from './SlotPicker';

const METHODS: Record<PaymentMethod, [string, typeof CreditCard]> = {
  card: [tk('Credit / Debit Card'), CreditCard],
  wallet: [tk('Mobile Wallet'), Wallet],
  kiosk: [tk('Fawry'), Store],
};

const Row = ({ onClick, children, disabled }: { onClick: () => void; children: ReactNode; disabled?: boolean }) => (
  <button type="button" disabled={disabled} onClick={onClick} className="tw-flex tw-w-full tw-items-center tw-justify-between tw-rounded-xl tw-border tw-p-3 tw-text-start tw-text-sm tw-font-medium hover:tw-bg-[#D2EBE7] disabled:tw-opacity-40">{children}</button>
);

function PayStep({ held }: { held: Appointment }) {
  const { t, money, day, time } = useLang();
  const navigate = useNavigate();
  const names = useNames();
  const doctor = useDoctors().data?.find((d) => d.id === held.doctorId);
  const methods = useQuery({ queryKey: ['payment-methods'], queryFn: api.paymentMethods });
  const [method, setMethod] = useState<PaymentMethod>('card');
  const pay = useMutation({ mutationFn: () => api.checkout(held.id, method), onSuccess: (p) => void navigate(`/checkout/${p.id}`) });
  return (
    <>
      <div className="tw-rounded-xl tw-bg-[#D2EBE7] tw-p-3 tw-text-sm">
        <b>{names.doctor(held.doctorId)}</b> · {doctor && names.specialty(doctor.specialtyKey)}<br />{names.branch(held.branchId)} · {day(held.startsAt)} · {time(held.startsAt)}
        <div className="tw-mt-1 tw-flex tw-justify-between tw-font-medium"><span>{t('Total')}</span><span>{money(held.fee)}</span></div>
      </div>
      <Load q={methods}>
        {(list) => <>{list.map((m) => { const [label, Icon] = METHODS[m]; return <button key={m} type="button" aria-pressed={method === m} onClick={() => setMethod(m)} className={`tw-flex tw-w-full tw-items-center tw-gap-3 tw-rounded-xl tw-border tw-p-3 tw-text-sm tw-font-medium ${method === m ? 'tw-border-[#0B8FAC] tw-bg-[#D2EBE7]' : ''}`}><Icon size={18} aria-hidden />{t(label)}</button>; })}</>}
      </Load>
      <ErrorNote error={pay.error} />
      <Btn k="g" cls="tw-w-full" disabled={pay.isPending} onClick={() => pay.mutate()}>{pay.isPending ? t('Processing payment…') : t('Pay {{amount}}', { amount: money(held.fee) })}</Btn>
      <div className="tw-flex tw-items-center tw-gap-1 tw-text-[11px] tw-text-slate-500"><ShieldCheck size={12} aria-hidden />{t('Slot is held for 10 minutes and confirmed only after the gateway confirms payment.')}</div>
    </>
  );
}

export function BookingPage() {
  const { t, pick } = useLang();
  const [params, setParams] = useSearchParams();
  const specialties = useSpecialties();
  const doctors = useDoctors();
  const branches = useBranches();
  const [branchId, setBranchId] = useState('');
  const [startsAt, setStartsAt] = useState<string | null>(null);
  const [held, setHeld] = useState<Appointment | null>(null);
  // Set when the patient books because a doctor asked to see them. The booking is linked to that conversation.
  const linked = params.get('conversation') ?? undefined;
  const hold = useMutation({ mutationFn: (v: { doctor: string; at: string }) => api.hold(v.doctor, branchId, v.at, linked), onSuccess: setHeld });

  if (!specialties.data || !doctors.data || !branches.data) return <BookingFrame step={0}><Loading /></BookingFrame>;
  // Links from doctor cards, triage and cases fill in the first steps.
  const wanted = doctors.data.find((d) => d.id === params.get('doctor') && d.isActive);
  const specialty = specialties.data.find((s) => s.key === (wanted?.specialtyKey ?? params.get('specialty')) && s.isBookable && s.isActive);
  const doctor = specialty && wanted;
  const step = !specialty ? 0 : !branchId ? 1 : !doctor ? 2 : !held ? 3 : 4;
  const go = (next: Record<string, string>) => setParams(linked ? { ...next, conversation: linked } : next, { replace: true });
  const back = () => {
    if (step === 1) go({});
    if (step === 2) setBranchId('');
    if (step === 3 && specialty) go({ specialty: specialty.key });
    setStartsAt(null);
    hold.reset();
  };
  const team = doctors.data.filter((d) => d.specialtyKey === specialty?.key);
  return (
    <BookingFrame step={step} after={step > 0 && step < 4 && <button type="button" className="tw-mt-3 tw-text-xs tw-font-medium tw-text-[#0B8FAC]" onClick={back}>← {t('Back')}</button>}>
      {linked && step < 4 && <div className="tw-rounded-xl tw-bg-[#D2EBE7] tw-p-3 tw-text-xs tw-text-[#444444]">{t('Your doctor asked to see you. This booking answers that request.')}</div>}
      {step === 0 && specialties.data.filter((s) => s.isBookable).map((s) => <Row key={s.key} disabled={!s.isActive} onClick={() => go({ specialty: s.key })}>{pick(s.nameEn, s.nameAr)}{!s.isActive && <Unavailable />}</Row>)}
      {step === 1 && branches.data.map((b) => <Row key={b.id} disabled={!b.isActive} onClick={() => setBranchId(b.id)}><span className="tw-flex tw-items-center tw-gap-2"><MapPin size={16} aria-hidden />{pick(b.nameEn, b.nameAr)}</span>{!b.isActive && <Unavailable />}</Row>)}
      {step === 2 && team.map((d) => <Row key={d.id} disabled={!d.isActive} onClick={() => go({ doctor: d.id })}>{pick(d.nameEn, d.nameAr)}{d.isActive ? <span className="tw-text-xs tw-text-[#2FB67C]">{t('Available')}</span> : <Unavailable />}</Row>)}
      {step === 2 && !team.length && <Muted>{t('No doctors in this specialty yet.')}</Muted>}
      {step === 3 && doctor && (
        <>
          <SlotPicker doctorId={doctor.id} value={startsAt} onChange={setStartsAt} />
          <ErrorNote error={hold.error} />
          <Btn cls="tw-w-full" disabled={!startsAt || hold.isPending} onClick={() => startsAt && hold.mutate({ doctor: doctor.id, at: startsAt })}>{t('Continue to payment')}</Btn>
        </>
      )}
      {step === 4 && held && <PayStep held={held} />}
    </BookingFrame>
  );
}
