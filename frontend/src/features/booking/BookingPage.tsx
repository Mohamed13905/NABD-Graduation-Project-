import { useMutation, useQuery } from '@tanstack/react-query';
import { CreditCard, MapPin, ShieldCheck, Store, Wallet } from 'lucide-react';
import { useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { api, type Appointment, type PaymentMethod } from '../../api';
import { useBranches, useDoctors, useNames, useSpecialties } from '../../components/catalogue';
import { SpecialtyIcon } from '../../components/icons';
import { Card, Empty, ErrorNote, Load, Loading, PageTitle } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { SlotPicker } from './SlotPicker';

const METHODS: Record<PaymentMethod, [string, typeof CreditCard]> = {
  card: [tk('Credit or debit card'), CreditCard],
  wallet: [tk('Mobile wallet'), Wallet],
  kiosk: [tk('Pay at a kiosk'), Store],
};
const STEPS = [tk('Specialty'), tk('Doctor'), tk('Branch'), tk('Time'), tk('Payment')];

function PayStep({ held }: { held: Appointment }) {
  const { t, money } = useLang();
  const navigate = useNavigate();
  const methods = useQuery({ queryKey: ['payment-methods'], queryFn: api.paymentMethods });
  const [method, setMethod] = useState<PaymentMethod>('card');
  const pay = useMutation({ mutationFn: () => api.checkout(held.id, method), onSuccess: (p) => navigate(`/checkout/${p.id}`) });
  return (
    <>
      <Load q={methods}>
        {(list) => (
          <div className="d-flex flex-column gap-2">
            {list.map((m) => {
              const [label, Icon] = METHODS[m];
              return (
                <label key={m} className="d-flex align-items-center gap-3 border rounded-3 p-3">
                  <input type="radio" className="form-check-input mt-0" name="method" checked={method === m} onChange={() => setMethod(m)} />
                  <Icon size={20} aria-hidden />{t(label)}
                </label>
              );
            })}
          </div>
        )}
      </Load>
      <p className="small text-body-secondary d-flex gap-2 mt-3">
        <ShieldCheck size={18} className="flex-shrink-0" aria-hidden />
        {t('You pay on Paymob’s secure page. Your time is held for 10 minutes and confirmed only after payment succeeds.')}
      </p>
      <ErrorNote error={pay.error} />
      <button type="button" className="btn btn-primary w-100 mt-2" disabled={pay.isPending} onClick={() => pay.mutate()}>{t('Continue to pay {{amount}}', { amount: money(held.fee) })}</button>
    </>
  );
}

export function BookingPage() {
  const { t, pick, money, date, time } = useLang();
  const [params, setParams] = useSearchParams();
  const names = useNames();
  const specialties = useSpecialties();
  const doctors = useDoctors();
  const branches = useBranches();
  const [branchId, setBranchId] = useState('');
  const [startsAt, setStartsAt] = useState<string | null>(null);
  const [held, setHeld] = useState<Appointment | null>(null);
  const hold = useMutation({ mutationFn: (v: { doctor: string; at: string }) => api.hold(v.doctor, branchId, v.at), onSuccess: setHeld });

  if (!specialties.data || !doctors.data || !branches.data) return <Loading />;
  // Links from doctor cards, triage and cases fill in the first steps.
  const wanted = doctors.data.find((d) => d.id === params.get('doctor') && d.isActive);
  const specialty = specialties.data.find((s) => s.key === (wanted?.specialtyKey ?? params.get('specialty')) && s.isBookable && s.isActive);
  const doctor = specialty && wanted;
  const step = !specialty ? 0 : !doctor ? 1 : !branchId ? 2 : !held ? 3 : 4;
  const back = () => {
    if (step === 1) setParams({});
    if (step === 2 && specialty) setParams({ specialty: specialty.key });
    if (step === 3) setBranchId('');
    setHeld(null);
    setStartsAt(null);
    hold.reset();
  };
  const open = doctors.data.filter((d) => d.specialtyKey === specialty?.key);

  return (
    <div className="container py-4" style={{ maxWidth: '50rem' }}>
      <PageTitle>{t('Book an appointment')}</PageTitle>
      <ol className="nabd-steps">{STEPS.map((s, i) => <li key={s} className={i <= step ? 'done' : ''} aria-current={i === step ? 'step' : undefined}>{t(s)}</li>)}</ol>
      {doctor && (
        <div className="nabd-tint rounded-4 p-3 mb-3">
          <strong>{pick(doctor.nameEn, doctor.nameAr)}</strong> · {names.specialty(doctor.specialtyKey)} · {money(doctor.fee)}
          {branchId && <div>{names.branch(branchId)}{held && ` · ${date(held.startsAt)} · ${time(held.startsAt)}`}</div>}
        </div>
      )}
      <Card>
        {step === 0 && (
          <div className="row row-cols-2 row-cols-md-3 g-3">
            {specialties.data.filter((s) => s.isBookable).map((s) => (
              <div className="col" key={s.key}>
                <button type="button" className="nabd-choice" disabled={!s.isActive} onClick={() => setParams({ specialty: s.key })}>
                  <SpecialtyIcon name={s.icon} />
                  <div className="mt-2">{pick(s.nameEn, s.nameAr)}</div>
                  {!s.isActive && <small>{t('Unavailable')}</small>}
                </button>
              </div>
            ))}
          </div>
        )}
        {step === 1 && (open.length === 0 ? <Empty>{t('No doctors in this specialty yet.')}</Empty> : (
          <div className="d-flex flex-column gap-2">
            {open.map((d) => (
              <button key={d.id} type="button" className="nabd-choice text-start d-flex justify-content-between align-items-center gap-3 h-auto" disabled={!d.isActive} onClick={() => setParams({ doctor: d.id })}>
                <span><strong>{pick(d.nameEn, d.nameAr)}</strong><span className="d-block small">{pick(d.titleEn, d.titleAr)}</span></span>
                <span className="text-nowrap">{d.isActive ? money(d.fee) : t('Unavailable')}</span>
              </button>
            ))}
          </div>
        ))}
        {step === 2 && (
          <div className="d-flex flex-column gap-2">
            {branches.data.map((b) => (
              <button key={b.id} type="button" className="nabd-choice text-start d-flex align-items-center gap-3 h-auto" disabled={!b.isActive} onClick={() => setBranchId(b.id)}>
                <MapPin size={20} className="flex-shrink-0" aria-hidden />
                <span><strong>{pick(b.nameEn, b.nameAr)}</strong><span className="d-block small">{b.isActive ? pick(b.addressEn, b.addressAr) : t('Unavailable')}</span></span>
              </button>
            ))}
          </div>
        )}
        {step === 3 && doctor && (
          <>
            <SlotPicker doctorId={doctor.id} value={startsAt} onChange={setStartsAt} />
            <div className="mt-3"><ErrorNote error={hold.error} /></div>
            <button type="button" className="btn btn-primary w-100 mt-3" disabled={!startsAt || hold.isPending} onClick={() => startsAt && hold.mutate({ doctor: doctor.id, at: startsAt })}>{t('Hold this time and continue')}</button>
          </>
        )}
        {step === 4 && held && <PayStep held={held} />}
      </Card>
      {step > 0 && <button type="button" className="btn btn-link mt-2" onClick={back}>{t('Back')}</button>}
    </div>
  );
}
