import { useMutation, useQuery } from '@tanstack/react-query';
import { CircleCheck, CircleX } from 'lucide-react';
import { Link, useParams } from 'react-router-dom';
import { api } from '../../api';
import { useNames } from '../../components/catalogue';
import { Card, ErrorNote, Load } from '../../components/ui';
import { useLang } from '../../i18n';

/** Shows the payment result. In demo mode it also stands in for Paymob's hosted page. */
export function CheckoutPage() {
  const { id = '' } = useParams();
  const { t, date, time, money } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['payment', id], queryFn: () => api.payment(id) });
  const pay = useMutation({ mutationFn: (ok: boolean) => api.simulateWebhook(id, ok) });
  return (
    <div className="container py-5" style={{ maxWidth: '34rem' }}>
      <Load q={q}>
        {(p) => (
          <Card className="text-center">
            {p.status === 'Pending' && (
              <>
                <h1 className="h4">{t('Demo payment page')}</h1>
                <p>{t('Paymob’s secure page opens here in the real system. No money is charged.')}</p>
                <p className="fs-3 fw-bold">{money(p.amount)}</p>
                <ErrorNote error={pay.error} />
                <div className="d-grid gap-2">
                  <button type="button" className="btn btn-success" disabled={pay.isPending} onClick={() => pay.mutate(true)}>{t('Simulate successful payment')}</button>
                  <button type="button" className="btn btn-outline-danger" disabled={pay.isPending} onClick={() => pay.mutate(false)}>{t('Simulate failed payment')}</button>
                </div>
              </>
            )}
            {p.status === 'Paid' && (
              <>
                <CircleCheck size={56} className="text-success mb-2" aria-hidden />
                <h1 className="h4">{t('Booking confirmed')}</h1>
                <p>{names.doctor(p.appointment.doctorId)}<br />{date(p.appointment.startsAt)} · {time(p.appointment.startsAt)}<br />{names.branch(p.appointment.branchId)}</p>
                <p className="small text-body-secondary">{t('Receipt')} <span dir="ltr">{p.id.slice(0, 8).toUpperCase()}</span></p>
                <Link className="btn btn-primary" to="/appointments">{t('My appointments')}</Link>
              </>
            )}
            {p.status === 'Failed' && (
              <>
                <CircleX size={56} className="text-danger mb-2" aria-hidden />
                <h1 className="h4">{t('Payment did not go through')}</h1>
                <p>{t('Your appointment is not confirmed. You can try again.')}</p>
                <Link className="btn btn-primary" to={`/book?doctor=${p.appointment.doctorId}`}>{t('Try again')}</Link>
              </>
            )}
          </Card>
        )}
      </Load>
    </div>
  );
}
