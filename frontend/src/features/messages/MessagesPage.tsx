import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useMemo, useRef, useState } from 'react';
import type { Attachment, ThreadInfo } from '../../api';
import { useAuth } from '../../app/auth';
import { Bubble } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { Card, Load, Muted, Page, PageName } from '../../components/ui';
import { useLang } from '../../i18n';
import { messagesService, type MessagesService } from '../../services/messagesService';
import { recordsService } from '../../services/recordsService';
import { onMessageCreated } from '../../services/signalrService';
import { PatientLink } from '../records/PatientDrawer';

const idOf = (x: ThreadInfo) => `${x.patientId}|${x.doctorId}`;

function Log({ thread, service }: { thread: ThreadInfo; service: MessagesService }) {
  const { t } = useLang();
  const { user } = useAuth();
  const qc = useQueryClient();
  const end = useRef<HTMLDivElement>(null);
  const q = useQuery({ queryKey: ['messages', idOf(thread)], queryFn: () => service.messages(thread) });
  const count = q.data?.length ?? 0;
  useEffect(() => { void end.current?.scrollIntoView({ block: 'nearest' }); }, [count]);
  // Reading the thread marked it read on the server, so the unread count is old.
  const loaded = q.dataUpdatedAt;
  useEffect(() => { if (loaded && thread.unread) void qc.invalidateQueries({ queryKey: ['threads'] }); }, [loaded, thread.unread, qc]);
  const send = async (text: string, attachment?: Attachment) => {
    await service.send(thread, text, attachment);
    void qc.invalidateQueries({ queryKey: ['messages', idOf(thread)] });
    void qc.invalidateQueries({ queryKey: ['threads'] });
  };
  return (
    <>
      <div className="tw-flex-1 tw-space-y-2 tw-overflow-y-auto tw-p-3" aria-live="polite">
        <Load q={q}>{(list) => <>{list.map((m) => <Bubble key={m.id} mine={m.from === user?.role} text={m.text} attachment={m.attachment} />)}</>}</Load>
        <div ref={end} />
      </div>
      <div className="tw-border-t tw-p-3"><ChatComposer placeholder={t('Write a message…')} onSend={send} /></div>
    </>
  );
}

function Threads({ list, service }: { list: ThreadInfo[]; service: MessagesService }) {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const isDoctor = user?.role === 'Doctor';
  // The demo has no names on its threads, so they come from the patient list.
  const patients = useQuery({ queryKey: ['patient-list'], queryFn: recordsService.patients, enabled: isDoctor && list.some((x) => !x.patientNameEn) });
  const [active, setActive] = useState('');
  const current = list.find((x) => idOf(x) === active) ?? list[0];
  const patientName = (x: ThreadInfo): [string, string] => {
    if (x.patientNameEn) return [x.patientNameEn, x.patientNameAr ?? x.patientNameEn];
    const p = patients.data?.find((y) => y.id === x.patientId);
    return p ? [p.nameEn, p.nameAr] : ['', ''];
  };
  const title = (x: ThreadInfo) => {
    const name = isDoctor ? pick(...patientName(x)) : x.doctorNameEn ? pick(x.doctorNameEn, x.doctorNameAr ?? x.doctorNameEn) : names.doctor(x.doctorId);
    return x.unread ? `${name} (${x.unread})` : name;
  };
  if (!current) return <Card><Muted>{isDoctor ? t('No messages yet.') : t('Book an appointment to message a doctor.')}</Muted></Card>;
  const [nameEn, nameAr] = patientName(current);
  return (
    <div className="tw-mx-auto tw-flex tw-h-[520px] tw-max-w-lg tw-flex-col tw-rounded-2xl tw-border tw-bg-white">
      <div className="tw-flex tw-items-center tw-justify-between tw-gap-2 tw-border-b tw-p-3 tw-font-medium">
        <div>{isDoctor ? nameEn && <PatientLink id={current.patientId} nameEn={nameEn} nameAr={nameAr} /> : title(current)} <span className="tw-text-xs tw-font-normal tw-text-slate-500">{isDoctor ? pick('Patient', 'المريض') : t('Your assigned doctor')}</span></div>
        {list.length > 1 && <select aria-label={t('Choose a conversation')} value={idOf(current)} onChange={(e) => setActive(e.target.value)} className="tw-rounded-xl tw-border tw-p-1 tw-text-xs">{list.map((x) => <option key={idOf(x)} value={idOf(x)}>{title(x)}</option>)}</select>}
      </div>
      <Log key={idOf(current)} thread={current} service={service} />
    </div>
  );
}

/** Patient and doctor messages. Used by both roles. New messages arrive live. */
export function MessagesPage({ bare }: { bare?: boolean }) {
  const { t } = useLang();
  const { user } = useAuth();
  const qc = useQueryClient();
  const role = user?.role === 'Doctor' ? 'Doctor' : 'Patient';
  const service = useMemo(() => messagesService(role), [role]);
  const threads = useQuery({ queryKey: ['threads'], queryFn: service.threads });
  useEffect(() => onMessageCreated(() => {
    void qc.invalidateQueries({ queryKey: ['threads'] });
    void qc.invalidateQueries({ queryKey: ['messages'] });
  }), [qc]);
  const body = <Load q={threads}>{(list) => <Threads list={list} service={service} />}</Load>;
  return bare ? <><PageName>{t('Messages')}</PageName>{body}</> : <Page name={t('Doctor Chat')}>{body}</Page>;
}
