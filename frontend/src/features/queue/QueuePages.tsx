import { useMutation, useQuery } from '@tanstack/react-query';
import { Bell } from 'lucide-react';
import { api, type QueueEntry } from '../../api';
import { useDoctors, useNames } from '../../components/catalogue';
import { Btn, Card, ErrorNote, Load, Muted, Page, PageName } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { PatientLink } from '../records/PatientDrawer';

export function PatientQueuePage() {
  const { t, pick } = useLang();
  const names = useNames();
  const doctors = useDoctors().data;
  const q = useQuery({ queryKey: ['my-queue'], queryFn: api.myQueue });
  return (
    <Page name={pick('Live Queue', 'متابعة الدور المباشر')}>
      <div className="tw-mx-auto tw-max-w-md tw-space-y-3" aria-live="polite">
        <Load q={q}>
          {(data) => {
            if (!data) return <Card><Muted>{t('You are not in a queue today.')}</Muted></Card>;
            const { me, ahead, serving } = data;
            return (
              <>
                {me.status === 'InConsultation' && <div className="tw-rounded-2xl tw-bg-[#2FB67C] tw-p-6 tw-text-center tw-text-white"><div className="tw-flex tw-justify-center"><Bell size={40} aria-hidden /></div><div className="tw-mt-1 tw-text-xl tw-font-medium">{t('Your turn now – please enter the clinic')}</div></div>}
                {me.status === 'Done' && <div className="tw-rounded-2xl tw-bg-white tw-p-6 tw-text-center tw-font-medium">{t('Your consultation is complete. Check Medical History for any prescription.')}</div>}
                {me.status === 'Waiting' && <div className="tw-rounded-2xl tw-bg-[#F2A93B]/25 tw-p-6 tw-text-center"><div className="tw-text-sm">{t('Your ticket')}</div><div className="tw-text-5xl tw-font-medium">#{me.number}</div><div className="tw-mt-2">{t('{{n}} patient(s) ahead of you', { n: ahead })}</div></div>}
                <Card><div className="tw-text-xs tw-text-slate-500">{t('Now serving')}</div><div className="tw-text-lg tw-font-medium">{serving ? `#${serving}` : '—'}</div><div className="tw-mt-1 tw-text-xs tw-text-slate-500">{names.doctor(me.doctorId)} · {names.specialty(doctors?.find((d) => d.id === me.doctorId)?.specialtyKey ?? null)} · {t('updates live')}</div></Card>
              </>
            );
          }}
        </Load>
      </div>
    </Page>
  );
}

const STATUS: Record<QueueEntry['status'], [string, string]> = {
  Waiting: [tk('Waiting'), 'bdg bdg-wait'],
  InConsultation: [tk('In Consultation / Pending'), 'bdg bdg-in'],
  Done: [tk('Done'), 'bdg bdg-done'],
};

export function DoctorQueuePage() {
  const { t, pick } = useLang();
  const q = useQuery({ queryKey: ['doctor-queue'], queryFn: api.doctorQueue });
  const next = useMutation({ mutationFn: api.callNext });
  const finish = useMutation({ mutationFn: api.finishCurrent });
  const title = pick('Live Queue', 'قائمة الانتظار');
  return (
    <>
      <PageName>{title}</PageName>
      <Load q={q}>
        {(list) => {
          const busy = list.some((x) => x.status === 'InConsultation');
          return (
            <Card>
              <div className="tw-mb-3 tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2">
                <div className="tw-font-medium">{title}</div>
                <div className="tw-flex tw-gap-2">
                  <Btn disabled={busy || next.isPending || !list.some((x) => x.status === 'Waiting')} onClick={() => next.mutate()}>{t('Come / استدعاء المريض')}</Btn>
                  <Btn k="g" disabled={!busy || finish.isPending} onClick={() => finish.mutate()}>{t('Done / Available (إنهاء الكشف)')}</Btn>
                </div>
              </div>
              <ErrorNote error={next.error ?? finish.error} />
              {!list.length && <Muted>{t('No patients in the queue.')}</Muted>}
              {list.map((x) => <div key={x.id} className="tw-flex tw-items-center tw-justify-between tw-border-b tw-py-2 tw-text-sm"><span><b>#{x.number}</b> · <PatientLink id={x.patientId} nameEn={x.patientNameEn} nameAr={x.patientNameAr} /></span><span className={`tw-rounded-full tw-px-2 tw-py-0.5 tw-text-xs tw-font-medium ${STATUS[x.status][1]}`}>{t(STATUS[x.status][0])}</span></div>)}
            </Card>
          );
        }}
      </Load>
    </>
  );
}
