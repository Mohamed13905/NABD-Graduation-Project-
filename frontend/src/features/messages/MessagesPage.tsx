import { useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, ArrowRight, FileText, Image, MessageCircle, Mic, Search, UserRound, Video } from 'lucide-react';
import { useEffect, useMemo, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import type { Attachment, DirectMessage, ThreadInfo } from '../../api';
import { useAuth } from '../../app/auth';
import { Bubble } from '../../components/Attachment';
import { useDoctors, useNames } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { ReadReceipt } from '../../components/ReadReceipt';
import { btn, Load, Page, PageName } from '../../components/ui';
import { useLang } from '../../i18n';
import { messagesService, type MessagesService } from '../../services/messagesService';
import { recordsService } from '../../services/recordsService';
import { onMessageCreated, onReceipt } from '../../services/signalrService';
import { PatientLink } from '../records/PatientDrawer';
import { applyReceipt, useMarkRead } from './receipts';

const idOf = (x: ThreadInfo) => `${x.patientId}|${x.doctorId}`;

/** One row of the list, with its names already looked up. */
interface Contact { id: string; thread: ThreadInfo; nameEn: string; nameAr: string; detail: string; available?: boolean }

/** The time today, "Yesterday", or the date. */
function useWhen() {
  const { t, time, dayMonth } = useLang();
  return (at?: string) => {
    if (!at) return '';
    const yesterday = new Date();
    yesterday.setDate(yesterday.getDate() - 1);
    const day = new Date(at).toDateString();
    return day === new Date().toDateString() ? time(at) : day === yesterday.toDateString() ? t('Yesterday') : dayMonth(at);
  };
}

function Preview({ thread }: { thread: ThreadInfo }) {
  const { t } = useLang();
  const { user } = useAuth();
  const m = thread.lastMessage;
  if (!m) return <span className="tw-truncate">{t('No messages yet.')}</span>;
  const kind = m.attachment?.kind;
  const Icon = kind && { image: Image, voice: Mic, video: Video, file: FileText }[kind];
  const file = kind === 'image' ? t('Photo') : kind === 'voice' ? t('Voice note') : kind === 'video' ? t('Video') : m.attachment?.name;
  return (
    <span className="tw-flex tw-min-w-0 tw-items-center tw-gap-1">
      {m.from === user?.role && <span className="tw-shrink-0">{t('You:')}</span>}
      {Icon && <Icon size={13} className="tw-shrink-0" aria-hidden />}
      <span dir="auto" className="tw-truncate">{m.text || file}</span>
    </span>
  );
}

const Avatar = ({ cls }: { cls: string }) => <span className={`tw-flex tw-shrink-0 tw-items-center tw-justify-center tw-rounded-full tw-bg-gradient-to-br tw-from-brand2 tw-to-brand tw-text-white ${cls}`}><UserRound size={20} aria-hidden /></span>;

function Log({ thread, service }: { thread: ThreadInfo; service: MessagesService }) {
  const { t } = useLang();
  const { user } = useAuth();
  const when = useWhen();
  const qc = useQueryClient();
  const box = useRef<HTMLDivElement>(null);
  const content = useRef<HTMLDivElement>(null);
  const atEnd = useRef(true);
  const lastTop = useRef(0);
  const q = useQuery({ queryKey: ['messages', idOf(thread)], queryFn: () => service.messages(thread), staleTime: 0 });
  const count = q.data?.length ?? 0;
  const toEnd = () => { if (box.current) box.current.scrollTop = box.current.scrollHeight; };
  useEffect(toEnd, [count]);
  // Only moving up counts as leaving the end. Content that grows below also leaves a gap, but nobody scrolled.
  const onScroll = (b: HTMLDivElement) => {
    if (b.scrollHeight - b.scrollTop - b.clientHeight < 40) atEnd.current = true;
    else if (b.scrollTop < lastTop.current) atEnd.current = false;
    lastTop.current = b.scrollTop;
  };
  // Photos arrive after the text and push it up. Stay on the newest message, unless the reader scrolled away.
  useEffect(() => {
    if (!content.current || typeof ResizeObserver === 'undefined') return;
    const watch = new ResizeObserver(() => { if (atEnd.current) toEnd(); });
    watch.observe(content.current);
    return () => watch.disconnect();
  }, []);
  const unread = (q.data ?? []).filter((m) => m.from !== user?.role && m.status && m.status !== 'read').map((m) => m.id);
  useMarkRead(box, unread, async (lastId) => {
    await service.markRead(lastId);
    const messageIds = unread.slice(0, unread.indexOf(lastId) + 1);
    qc.setQueryData<DirectMessage[]>(['messages', idOf(thread)], (list) => list && applyReceipt(list, { messageIds, readAt: new Date().toISOString() }));
    void qc.invalidateQueries({ queryKey: ['threads'] });
  });
  const send = async (text: string, attachment?: Attachment) => {
    await service.send(thread, text, attachment);
    void qc.invalidateQueries({ queryKey: ['messages', idOf(thread)] });
    void qc.invalidateQueries({ queryKey: ['threads'] });
  };
  return (
    <>
      <div ref={box} role="log" aria-label={t('Messages')} tabIndex={0} onScroll={(e) => onScroll(e.currentTarget)} className="tw-flex-1 tw-overflow-y-auto tw-bg-[#F8FAFC] tw-p-4">
        <div ref={content} className="tw-space-y-3">
        <Load q={q}>{(list) => <>
          {!list.length && <div className="tw-py-12 tw-text-center tw-text-sm tw-text-slate-500">{t('No messages yet. Write the first one.')}</div>}
          {list.map((m) => {
            const mine = m.from === user?.role;
            return (
              <div key={m.id} className={`tw-flex tw-flex-col tw-gap-1 [overflow-wrap:anywhere] ${mine ? 'tw-items-end' : 'tw-items-start'}`}>
                <Bubble mine={mine} text={m.text} attachment={m.attachment} />
                <div data-message={m.id} className="tw-flex tw-items-center tw-gap-1 tw-px-1 tw-text-[11px] tw-text-slate-500">
                  <time dateTime={m.at}>{when(m.at)}</time>
                  {mine && <ReadReceipt status={m.status ?? 'delivered'} deliveredAt={m.deliveredAt} readAt={m.readAt} />}
                </div>
              </div>
            );
          })}
        </>}</Load>
        </div>
      </div>
      <div className="tw-border-t tw-p-3"><ChatComposer placeholder={t('Write a message…')} onSend={send} /></div>
    </>
  );
}

/** The conversation list beside the open chat. Small screens show one at a time. */
function Inbox({ list, service }: { list: ThreadInfo[]; service: MessagesService }) {
  const { t, pick, lang } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const when = useWhen();
  const doctors = useDoctors().data;
  const isDoctor = user?.role === 'Doctor';
  // The demo has no names on its threads, so they come from the patient list.
  const patients = useQuery({ queryKey: ['patient-list'], queryFn: recordsService.patients, enabled: isDoctor && list.some((x) => !x.patientNameEn) });
  const [active, setActive] = useState('');
  const [search, setSearch] = useState('');

  const contacts = list.map((x): Contact => {
    if (isDoctor) {
      const p = patients.data?.find((y) => y.id === x.patientId);
      const nameEn = x.patientNameEn ?? p?.nameEn ?? '';
      return { id: idOf(x), thread: x, nameEn, nameAr: x.patientNameAr ?? p?.nameAr ?? nameEn, detail: '' };
    }
    const d = doctors?.find((y) => y.id === x.doctorId);
    const nameEn = x.doctorNameEn ?? d?.nameEn ?? '';
    // The clinic's list leaves out doctors who are not active.
    return { id: idOf(x), thread: x, nameEn, nameAr: x.doctorNameAr ?? d?.nameAr ?? nameEn, detail: names.specialty(d?.specialtyKey ?? null), available: doctors && !!d?.isActive };
  });
  const find = search.trim().toLowerCase();
  const shown = contacts.filter((c) => `${c.nameEn} ${c.nameAr} ${c.detail}`.toLowerCase().includes(find));
  const current = contacts.find((c) => c.id === active);

  // The doctor area already has a side menu, so it needs a wider screen before the two sit side by side.
  const wide = isDoctor
    ? { list: 'lg:tw-flex lg:tw-w-72', empty: 'lg:tw-flex', back: 'lg:tw-hidden' }
    : { list: 'md:tw-flex md:tw-w-80', empty: 'md:tw-flex', back: 'md:tw-hidden' };
  const Back = lang === 'ar' ? ArrowRight : ArrowLeft;
  const book = <Link to="/book" className={btn('p')}>{t('Book Appointment')}</Link>;
  const searchLabel = isDoctor ? t('Search patients…') : t('Search doctor or specialty…');

  return (
    <div className="tw-flex tw-h-[calc(100vh-190px)] tw-min-h-[520px] tw-overflow-hidden tw-rounded-2xl tw-border tw-bg-white">
      <section aria-label={t('Conversations')} className={`tw-w-full tw-shrink-0 tw-flex-col tw-border-e tw-border-brand2/40 ${current ? 'tw-hidden' : 'tw-flex'} ${wide.list}`}>
        <div className="tw-space-y-3 tw-border-b tw-p-3">
          <div className="tw-font-medium">{isDoctor ? t('Messages') : t('Doctor Chat')}</div>
          <div className="tw-relative">
            <Search size={16} aria-hidden className="tw-pointer-events-none tw-absolute tw-start-3 tw-top-1/2 -tw-translate-y-1/2 tw-text-slate-400" />
            <input type="search" value={search} onChange={(e) => setSearch(e.target.value)} aria-label={searchLabel} placeholder={searchLabel} className="tw-w-full tw-rounded-full tw-border tw-py-2 tw-pe-4 tw-ps-9 tw-text-sm" />
          </div>
        </div>
        <div className="tw-flex-1 tw-space-y-1 tw-overflow-y-auto tw-p-2">
          {shown.map((c) => (
            <button key={c.id} type="button" aria-current={c.id === active || undefined} onClick={() => setActive(c.id)} className={`tw-flex tw-w-full tw-items-center tw-gap-3 tw-rounded-xl tw-p-3 tw-text-start tw-transition ${c.id === active ? 'tw-bg-brand-soft tw-text-[#444444]' : 'hover:tw-bg-brand2/30'}`}>
              <Avatar cls="tw-h-11 tw-w-11" />
              <span className="tw-min-w-0 tw-flex-1">
                <span className="tw-flex tw-items-center tw-justify-between tw-gap-2"><span className="tw-truncate tw-text-sm tw-font-medium">{pick(c.nameEn, c.nameAr)}</span><span className="tw-shrink-0 tw-text-[11px] tw-text-slate-500">{when(c.thread.lastMessageAt)}</span></span>
                {c.detail && <span className="tw-block tw-truncate tw-text-xs tw-text-brand">{c.detail}</span>}
                <span className="tw-flex tw-items-center tw-justify-between tw-gap-2 tw-text-xs tw-text-slate-500">
                  <Preview thread={c.thread} />
                  {c.thread.unread > 0 && <span className="tw-flex tw-h-5 tw-min-w-[20px] tw-shrink-0 tw-items-center tw-justify-center tw-rounded-full tw-bg-brand tw-px-1.5 tw-text-[11px] tw-text-white"><span aria-hidden>{c.thread.unread}</span><span className="visually-hidden">{t('{{n}} unread', { n: c.thread.unread })}</span></span>}
                </span>
              </span>
            </button>
          ))}
          {!shown.length && (
            <div className="tw-space-y-3 tw-p-6 tw-text-center tw-text-sm tw-text-slate-500">
              <div>{list.length ? t('No matching conversations') : isDoctor ? t('No messages yet.') : t('Book an appointment to message a doctor.')}</div>
              {!isDoctor && !list.length && <div className={wide.back}>{book}</div>}
            </div>
          )}
        </div>
      </section>
      {current ? (
        <div className="tw-flex tw-min-w-0 tw-flex-1 tw-flex-col">
          <div className="tw-flex tw-items-center tw-gap-3 tw-border-b tw-p-3">
            <button type="button" onClick={() => setActive('')} aria-label={t('Back to conversations')} className={`tw-rounded-full tw-p-2 tw-text-brand hover:tw-bg-brand2/30 ${wide.back}`}><Back size={20} aria-hidden /></button>
            <Avatar cls="tw-h-10 tw-w-10" />
            <div className="tw-min-w-0 tw-flex-1">
              <div className="tw-truncate tw-font-medium">{isDoctor ? <PatientLink id={current.thread.patientId} nameEn={current.nameEn} nameAr={current.nameAr} /> : pick(current.nameEn, current.nameAr)}</div>
              <div className="tw-flex tw-items-center tw-gap-2 tw-text-xs tw-text-slate-500">
                <span className="tw-truncate">{isDoctor ? pick('Patient', 'المريض') : current.detail}</span>
                {current.available !== undefined && <span className="tw-flex tw-shrink-0 tw-items-center tw-gap-1"><span className={`tw-h-2 tw-w-2 tw-rounded-full ${current.available ? 'tw-bg-[#2FB67C]' : 'tw-bg-[#DDDDDD]'}`} />{current.available ? t('Available') : t('Unavailable')}</span>}
              </div>
            </div>
          </div>
          <Log key={current.id} thread={current.thread} service={service} />
        </div>
      ) : (
        <div className={`tw-hidden tw-min-w-0 tw-flex-1 tw-flex-col tw-items-center tw-justify-center tw-gap-3 tw-bg-[#F8FAFC] tw-p-8 tw-text-center ${wide.empty}`}>
          <span className="tw-flex tw-h-20 tw-w-20 tw-items-center tw-justify-center tw-rounded-full tw-bg-brand-soft tw-text-brand"><MessageCircle size={36} strokeWidth={1.5} aria-hidden /></span>
          <div className="tw-font-medium">{list.length ? t('Choose a conversation') : t('No conversations yet')}</div>
          <p className="tw-max-w-xs tw-text-sm tw-text-slate-500">{isDoctor ? t('Patients with a visit appear here automatically.') : t('Doctors you book with appear here automatically.')}</p>
          {!isDoctor && book}
        </div>
      )}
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
  // Nothing here listens while the page is closed, so what was kept from last time may be missing messages.
  const threads = useQuery({ queryKey: ['threads'], queryFn: service.threads, staleTime: 0 });
  useEffect(() => onMessageCreated(() => {
    void qc.invalidateQueries({ queryKey: ['threads'] });
    void qc.invalidateQueries({ queryKey: ['messages'] });
  }), [qc]);
  const userId = user?.id;
  useEffect(() => onReceipt((change) => {
    if (!change.messageIds) return;
    const queryKey = ['messages', `${change.patientId}|${change.doctorId}`];
    const list = qc.getQueryData<DirectMessage[]>(queryKey);
    if (list) qc.setQueryData(queryKey, applyReceipt(list, change));
    // An answer already on its way may be older than this receipt, and a message just sent may not be here yet.
    if (qc.isFetching({ queryKey }) || (list && !change.messageIds.every((id) => list.some((m) => m.id === id)))) void qc.invalidateQueries({ queryKey });
    // Read in another tab of this user, so the unread count is old.
    if (change.readByUserId === userId) void qc.invalidateQueries({ queryKey: ['threads'] });
  }), [qc, userId]);
  const body = <Load q={threads}>{(list) => <Inbox list={list} service={service} />}</Load>;
  return bare ? <><PageName>{t('Messages')}</PageName>{body}</> : <Page name={t('Doctor Chat')}>{body}</Page>;
}
