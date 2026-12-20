import { useMutation, useQuery } from '@tanstack/react-query';
import { Check, X } from 'lucide-react';
import { Link, useParams } from 'react-router-dom';
import { api } from '../../api';
import { useNames } from '../../components/catalogue';
import { Btn, btn, ErrorNote, Load } from '../../components/ui';
import { useLang } from '../../i18n';
import { BookingFrame } from './BookingFrame';

/** Shows the payment result. In demo mode it also stands in for Paymob's hosted page. */
export function CheckoutPage() {
  const { id = '' } = useParams();
  const { t, day, time, money } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['payment', id], queryFn: () => api.payment(id) });
  const pay = useMutation({ mutationFn: (ok: boolean) => api.simulateWebhook(id, ok) });
  return (
    <BookingFrame step={q.data?.status === 'Paid' ? 5 : 4}>
      <Load q={q}>
        {(p) => (
          <div className="tw-space-y-2 tw-text-center">
            {p.status === 'Pending' && (
              <>
                <div className="tw-text-lg tw-font-medium">{t('Demo payment page')}</div>
                <div className="tw-text-sm tw-text-slate-500">{t('Paymob’s secure page opens here in the real system. No money is charged.')}</div>
                <div className="tw-rounded-xl tw-bg-[#D2EBE7] tw-p-3 tw-text-lg tw-font-medium">{money(p.amount)}</div>
                <ErrorNote error={pay.error} />
                <Btn k="g" cls="tw-w-full" disabled={pay.isPending} onClick={() => pay.mutate(true)}>{t('Simulate successful payment')}</Btn>
                <Btn k="o" cls="tw-w-full" disabled={pay.isPending} onClick={() => pay.mutate(false)}>{t('Simulate failed payment')}</Btn>
              </>
            )}
            {p.status === 'Paid' && (
              <>
                <div className="tw-mx-auto tw-flex tw-h-14 tw-w-14 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#2FB67C] tw-text-white"><Check size={28} aria-hidden /></div>
                <div className="tw-text-lg tw-font-medium" role="status">{t('Booking confirmed')}</div>
                <div className="tw-text-sm">{names.doctor(p.appointment.doctorId)} · {day(p.appointment.startsAt)} · {time(p.appointment.startsAt)}</div>
                <div className="tw-text-xs tw-text-slate-500">{t('Receipt #PAY-')}{p.id.slice(0, 8).toUpperCase()}</div>
                <Link className={btn()} to="/">{t('Done')}</Link>
              </>
            )}
            {p.status === 'Failed' && (
              <>
                <div className="tw-mx-auto tw-flex tw-h-14 tw-w-14 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#E0575B] tw-text-white"><X size={28} aria-hidden /></div>
                <div className="tw-text-lg tw-font-medium" role="status">{t('Payment did not go through')}</div>
                <div className="tw-text-sm">{t('Your appointment is not confirmed. You can try again.')}</div>
                <Link className={btn()} to={`/book?doctor=${p.appointment.doctorId}`}>{t('Try again')}</Link>
              </>
            )}
          </div>
        )}
      </Load>
    </BookingFrame>
  );
}
