import { useQuery } from '@tanstack/react-query';
import { useEffect, useRef, useState } from 'react';
import { api, type Attachment, type MessageThread } from '../../api';
import { useAuth } from '../../app/auth';
import { Bubble } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { Card, Load, Muted, Page, PageName } from '../../components/ui';
import { useLang } from '../../i18n';
import { PatientLink } from '../records/PatientDrawer';

const idOf = (x: MessageThread) => `${x.patientId}|${x.doctorId}`;

function Log({ thread }: { thread: MessageThread }) {
  const { t } = useLang();
  const { user } = useAuth();
  const end = useRef<HTMLDivElement>(null);
  useEffect(() => { void end.current?.scrollIntoView({ block: 'nearest' }); }, [thread.messages.length]);
  const send = async (text: string, attachment?: Attachment) => { await api.sendDirect({ patientId: thread.patientId, doctorId: thread.doctorId }, text, attachment); };
  return (
    <>
      <div className="tw-flex-1 tw-space-y-2 tw-overflow-y-auto tw-p-3" aria-live="polite">{thread.messages.map((m) => <Bubble key={m.id} mine={m.from === user?.role} text={m.text} attachment={m.attachment} />)}<div ref={end} /></div>
      <div className="tw-border-t tw-p-3"><ChatComposer placeholder={t('Write a message…')} onSend={send} /></div>
    </>
  );
}

function Threads({ list }: { list: MessageThread[] }) {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const isDoctor = user?.role === 'Doctor';
  const patients = useQuery({ queryKey: ['patients'], queryFn: api.patients, enabled: isDoctor });
  const [active, setActive] = useState('');
  const current = list.find((x) => idOf(x) === active) ?? list[0];
  const patient = (x: MessageThread) => patients.data?.find((p) => p.id === x.patientId);
  const title = (x: MessageThread) => { const p = patient(x); return isDoctor ? (p ? pick(p.nameEn, p.nameAr) : '') : names.doctor(x.doctorId); };
  if (!current) return <Card><Muted>{isDoctor ? t('No messages yet.') : t('Book an appointment to message a doctor.')}</Muted></Card>;
  const p = patient(current);
  return (
    <div className="tw-mx-auto tw-flex tw-h-[520px] tw-max-w-lg tw-flex-col tw-rounded-2xl tw-border tw-bg-white">
      <div className="tw-flex tw-items-center tw-justify-between tw-gap-2 tw-border-b tw-p-3 tw-font-medium">
        <div>{isDoctor ? p && <PatientLink id={p.id} nameEn={p.nameEn} nameAr={p.nameAr} /> : title(current)} <span className="tw-text-xs tw-font-normal tw-text-slate-500">{isDoctor ? pick('Patient', 'المريض') : t('Your assigned doctor')}</span></div>
        {list.length > 1 && <select aria-label={t('Choose a conversation')} value={idOf(current)} onChange={(e) => setActive(e.target.value)} className="tw-rounded-xl tw-border tw-p-1 tw-text-xs">{list.map((x) => <option key={idOf(x)} value={idOf(x)}>{title(x)}</option>)}</select>}
      </div>
      <Log key={idOf(current)} thread={current} />
    </div>
  );
}

/** Patient and doctor messages. Used by both roles. */
export function MessagesPage({ bare }: { bare?: boolean }) {
  const { t } = useLang();
  const threads = useQuery({ queryKey: ['threads'], queryFn: api.threads });
  const body = <Load q={threads}>{(list) => <Threads list={list} />}</Load>;
  return bare ? <><PageName>{t('Messages')}</PageName>{body}</> : <Page name={t('Doctor Chat')}>{body}</Page>;
}
