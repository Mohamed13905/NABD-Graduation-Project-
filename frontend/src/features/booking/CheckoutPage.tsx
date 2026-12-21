import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Check, X } from 'lucide-react';
import { useEffect } from 'react';
import { Link, Navigate, useParams } from 'react-router-dom';
import { api, type Appointment } from '../../api';
import { useNames } from '../../components/catalogue';
import { Btn, btn, ErrorNote, Load, Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { bookingService, returningPayment } from '../../services/bookingService';
import { usesServer } from '../../services/http';
import { onBookingChanged } from '../../services/signalrService';
import { BookingFrame } from './BookingFrame';

/** The booked visit, after payment or straight away for a free one. */
export function Confirmed({ appointment, receipt }: { appointment: Appointment; receipt?: string }) {
  const { t, day, time } = useLang();
  const names = useNames();
  return (
    <div className="tw-space-y-2 tw-text-center">
      <div className="tw-mx-auto tw-flex tw-h-14 tw-w-14 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#2FB67C] tw-text-white"><Check size={28} aria-hidden /></div>
      <div className="tw-text-lg tw-font-medium" role="status">{t('Booking confirmed')}</div>
      <div className="tw-text-sm">{names.doctor(appointment.doctorId)} · {day(appointment.startsAt)} · {time(appointment.startsAt)}</div>
      {receipt && <div className="tw-text-xs tw-text-slate-500">{t('Receipt #PAY-')}{receipt.slice(0, 8).toUpperCase()}</div>}
      <Link className={btn()} to="/appointments">{t('Done')}</Link>
    </div>
  );
}

/** Shows the payment result, live. In demo mode it also stands in for Paymob's hosted page. */
export function CheckoutPage() {
  const { id = '' } = useParams();
  const { t, money } = useLang();
  const qc = useQueryClient();
  const key = ['payment', id];
  // Only Paymob's signed callback confirms a payment. It may come a little after the patient returns.
  const q = useQuery({ queryKey: key, queryFn: () => bookingService.payment(id), refetchInterval: (query) => (query.state.data?.status === 'Pending' ? 5_000 : false) });
  useEffect(() => onBookingChanged(() => void qc.invalidateQueries({ queryKey: ['payment', id] })), [qc, id]);
  const pay = useMutation({ mutationFn: (ok: boolean) => api.simulateWebhook(id, ok) });
  return (
    <BookingFrame step={q.data?.status === 'Paid' ? 5 : 4}>
      <Load q={q}>
        {(p) => (
          <div className="tw-space-y-2 tw-text-center">
            {p.status === 'Pending' && !usesServer() && (
              <>
                <div className="tw-text-lg tw-font-medium">{t('Demo payment page')}</div>
                <div className="tw-text-sm tw-text-slate-500">{t('Paymob’s secure page opens here in the real system. No money is charged.')}</div>
                <div className="tw-rounded-xl tw-bg-brand-soft tw-p-3 tw-text-lg tw-font-medium">{money(p.amount)}</div>
                <ErrorNote error={pay.error} />
                <Btn k="g" cls="tw-w-full" disabled={pay.isPending} onClick={() => pay.mutate(true)}>{t('Simulate successful payment')}</Btn>
                <Btn k="o" cls="tw-w-full" disabled={pay.isPending} onClick={() => pay.mutate(false)}>{t('Simulate failed payment')}</Btn>
              </>
            )}
            {p.status === 'Pending' && usesServer() && (
              <>
                <div className="tw-text-lg tw-font-medium" role="status">{t('Waiting for the payment result…')}</div>
                <Muted>{t('This page updates by itself once the payment gateway confirms.')}</Muted>
              </>
            )}
            {p.status === 'Paid' && <Confirmed appointment={p.appointment} receipt={p.id} />}
            {(p.status === 'Failed' || p.status === 'Refund') && (
              <>
                <div className="tw-mx-auto tw-flex tw-h-14 tw-w-14 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#E0575B] tw-text-white"><X size={28} aria-hidden /></div>
                <div className="tw-text-lg tw-font-medium" role="status">{t('Payment did not go through')}</div>
                <div className="tw-text-sm">{p.status === 'Refund' ? t('Your payment arrived after the time was released, so the appointment is not confirmed. The clinic will refund it.') : t('Your appointment is not confirmed. You can try again.')}</div>
                <Link className={btn()} to={`/book?doctor=${p.appointment.doctorId}`}>{t('Try again')}</Link>
              </>
            )}
          </div>
        )}
      </Load>
    </BookingFrame>
  );
}

/** Paymob sends patients back here. The payment started in this tab decides where to go. */
export function PaymentReturnPage() {
  const id = returningPayment();
  return <Navigate to={id ? `/checkout/${id}` : '/appointments'} replace />;
}
