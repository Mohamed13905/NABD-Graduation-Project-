import { useMutation, useQuery } from '@tanstack/react-query';
import { Bell } from 'lucide-react';
import { api, type QueueEntry } from '../../api';
import { useNames } from '../../components/catalogue';
import { Card, Empty, ErrorNote, Load, PageTitle, Stat } from '../../components/ui';
import { tk, useLang } from '../../i18n';

export function PatientQueuePage() {
  const { t } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['my-queue'], queryFn: api.myQueue });
  return (
    <div className="container py-4" style={{ maxWidth: '34rem' }}>
      <PageTitle>{t('Live queue')}</PageTitle>
      <Load q={q}>
        {(data) => {
          if (!data) return <Card><Empty>{t('You are not in a queue today.')}</Empty></Card>;
          const { me, ahead, serving } = data;
          return (
            <div className="d-flex flex-column gap-3" aria-live="polite">
              {me.status === 'InConsultation' && <div className="text-bg-success rounded-4 p-4 text-center"><Bell size={40} aria-hidden /><p className="h4 mt-2 mb-0">{t('It’s your turn. Please enter the clinic.')}</p></div>}
              {me.status === 'Done' && <Card className="text-center"><p className="mb-0">{t('Your consultation is complete. Check your records for any prescription.')}</p></Card>}
              {me.status === 'Waiting' && (
                <div className="nabd-tint rounded-4 p-4 text-center">
                  <div>{t('Your number')}</div><div className="display-3 fw-bold">{me.number}</div>
                  <div>{ahead === 0 ? t('You are next') : t('Patients ahead of you: {{n}}', { n: ahead })}</div>
                </div>
              )}
              <Stat label={t('Now serving')} value={serving ?? '—'} />
              <p className="text-center text-body-secondary mb-0">{names.doctor(me.doctorId)} · {t('Updates live')}</p>
            </div>
          );
        }}
      </Load>
    </div>
  );
}

const STATUS: Record<QueueEntry['status'], [string, string]> = {
  Waiting: [tk('Waiting'), 'text-bg-warning'],
  InConsultation: [tk('In consultation'), 'text-bg-info'],
  Done: [tk('Done'), 'text-bg-success'],
};

export function DoctorQueuePage() {
  const { t, pick } = useLang();
  const q = useQuery({ queryKey: ['doctor-queue'], queryFn: api.doctorQueue });
  const next = useMutation({ mutationFn: api.callNext });
  const finish = useMutation({ mutationFn: api.finishCurrent });
  return (
    <>
      <PageTitle>{t('Live queue')}</PageTitle>
      <Load q={q}>
        {(list) => {
          const busy = list.some((x) => x.status === 'InConsultation');
          return (
            <Card
              title={t('Today’s patients')}
              action={
                <div className="d-flex gap-2">
                  <button type="button" className="btn btn-sm btn-primary" disabled={busy || next.isPending || !list.some((x) => x.status === 'Waiting')} onClick={() => next.mutate()}>{t('Call next patient')}</button>
                  <button type="button" className="btn btn-sm btn-success" disabled={!busy || finish.isPending} onClick={() => finish.mutate()}>{t('Finish consultation')}</button>
                </div>
              }
            >
              <ErrorNote error={next.error ?? finish.error} />
              {!list.length && <Empty>{t('No patients in the queue.')}</Empty>}
              <ol className="list-group list-group-flush">
                {list.map((x) => (
                  <li key={x.id} className="list-group-item bg-transparent px-0 d-flex align-items-center gap-3">
                    <strong className="fs-5">{x.number}</strong><span className="flex-grow-1">{pick(x.patientNameEn, x.patientNameAr)}</span><span className={`badge rounded-pill ${STATUS[x.status][1]}`}>{t(STATUS[x.status][0])}</span>
                  </li>
                ))}
              </ol>
            </Card>
          );
        }}
      </Load>
    </>
  );
}
