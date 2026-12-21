import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { CheckCircle2, HeartPulse, History, Lock, MessageCircle, Phone, Plus, RotateCw, Sparkles, TriangleAlert, X } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import type { Attachment, Conversation, ConversationStatus, TriageMessage } from '../../api';
import { useAuth } from '../../app/auth';
import { Bubble } from '../../components/Attachment';
import { useNames, useSpecialties } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { SpecialtyIcon } from '../../components/icons';
import { Btn, btn, ErrorNote, Load, Overlay, PageName, Unavailable } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { aiChatService, type Outgoing } from '../../services/aiChatService';
import { onConversationStatusChanged } from '../../services/signalrService';

const CHIPS = [tk('Chest pain'), tk('Headache'), tk('Since 3 days'), tk('No allergies')];

export const STATUS: Record<ConversationStatus, string> = {
  in_progress: tk('In progress'),
  pending_doctor_review: tk('Awaiting doctor review'),
  confirmed: tk('Reviewed by doctor'),
  edited: tk('Reviewed by doctor'),
  appointment_required: tk('The doctor would like to see you'),
  appointment_pending: tk('Visit awaiting payment'),
  appointment_confirmed: tk('Visit booked'),
};

/** Query keys include the patient, so two people on one browser never see each other's chats. */
const keys = (userId?: string) => ({ list: ['conversations', userId], one: (id: string) => ['conversation', userId, id] });

function Picker({ onStart }: { onStart: (c: Conversation) => void }) {
  const { t, lang, pick } = useLang();
  const { user } = useAuth();
  const list = useSpecialties();
  const [consent, setConsent] = useState(false);
  const start = useMutation({ mutationFn: (key: string) => aiChatService.start(key, lang), onSuccess: onStart });
  const first = user ? pick(user.nameEn, user.nameAr).split(' ')[0] : '';
  return (
    <div className="tw-space-y-6 tw-py-8 tw-text-center">
      <div className="tw-bg-gradient-to-r tw-from-[#0B8FAC] tw-to-[#7BC1B7] tw-bg-clip-text tw-text-4xl tw-font-medium tw-text-transparent">{t('Hello, {{name}}', { name: first })}</div>
      <div className="tw-text-slate-500">{t('Choose a specialty to start your triage conversation')}<div className="tw-mt-1 tw-text-xs">{t('The specialty stays the same for the whole conversation.')}</div></div>
      <label className="tw-flex tw-cursor-pointer tw-items-center tw-justify-center tw-gap-2 tw-text-sm"><input type="checkbox" checked={consent} onChange={(e) => setConsent(e.target.checked)} className="tw-h-4 tw-w-4 tw-accent-[#0B8FAC]" />{t('I agree that an AI service processes my messages, and that a doctor reviews them.')}</label>
      <ErrorNote error={start.error} />
      <Load q={list}>
        {(items) => (
          <div className="tw-grid tw-grid-cols-2 tw-gap-3 md:tw-grid-cols-3">
            {items.filter((s) => s.aiEnabled).map((s) => (
              <button key={s.key} type="button" disabled={!s.isActive || !consent || start.isPending} onClick={() => start.mutate(s.key)} className="tw-flex tw-flex-col tw-items-center tw-gap-2 tw-rounded-2xl tw-border tw-bg-white tw-p-4 tw-text-sm tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-[#7BC1B7] hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)] disabled:tw-opacity-60">
                <span className="tw-text-[#0B8FAC]"><SpecialtyIcon name={s.icon} /></span>{pick(s.nameEn, s.nameAr)}{!s.isActive && <Unavailable />}
              </button>
            ))}
          </div>
        )}
      </Load>
    </div>
  );
}

function Message({ m }: { m: TriageMessage }) {
  const { t } = useLang();
  if (m.role === 'patient') return <Bubble mine text={m.text} attachment={m.attachment} />;
  const red = m.kind === 'emergency';
  return (
    <div className="tw-flex tw-items-start tw-gap-3">
      <span className={`tw-mt-0.5 tw-flex tw-h-8 tw-w-8 tw-shrink-0 tw-items-center tw-justify-center tw-rounded-full tw-text-white ${red ? 'tw-bg-[#E0575B]' : 'tw-bg-[#0B8FAC]'}`}>{red ? <TriangleAlert size={16} aria-hidden /> : <Sparkles size={16} aria-hidden />}</span>
      <div dir="auto" className={`prewrap tw-pt-1 tw-text-sm tw-leading-7 ${red ? 'tw-rounded-xl tw-bg-[#E0575B]/10 tw-px-3 tw-py-2 tw-text-[#E0575B]' : ''}`}>
        {m.text}
        {red && <div><a className="tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-[#E0575B] tw-px-3 tw-py-1 tw-text-xs tw-text-white" href="tel:123"><Phone size={14} aria-hidden />{t('Call 123')}</a></div>}
      </div>
    </div>
  );
}

/** Shown at once when warning signs are found, before any doctor has looked. */
function EmergencyWarning() {
  const { t } = useLang();
  return (
    <div role="alert" className="tw-sticky tw-top-0 tw-z-[5] tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3 tw-rounded-xl tw-border tw-border-[#E0575B] tw-bg-[#FCEAEA] tw-p-4 tw-text-sm tw-text-[#E0575B]">
      <div className="tw-flex tw-items-start tw-gap-2"><TriangleAlert size={20} aria-hidden /><div><div className="tw-font-medium">{t('Warning signs found')}</div><div>{t('Call 123 or go to the nearest emergency room now. Do not wait for the doctor’s reply. Our medical team has been alerted.')}</div></div></div>
      <a className="tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-[#E0575B] tw-px-4 tw-py-2 tw-text-white" href="tel:123"><Phone size={16} aria-hidden />{t('Call 123')}</a>
    </div>
  );
}

/** What the patient sees once the chat has ended. Shows only what a doctor released. */
function Ended({ c }: { c: Conversation }) {
  const { t } = useLang();
  if (c.status === 'pending_doctor_review') {
    return <div role="status" className="tw-flex tw-items-start tw-gap-2 tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-3 tw-text-sm"><CheckCircle2 size={18} className="tw-text-[#2FB67C]" aria-hidden /><div><div className="tw-font-medium">{t('This conversation has ended and was sent for medical review.')}</div><div>{t('A doctor will review it. You will see the result here, and the conversation stays in your previous chats.')}</div></div></div>;
  }
  const book = c.status === 'appointment_required';
  return (
    <div className="tw-space-y-2 tw-rounded-xl tw-bg-[#D2EBE7] tw-p-3 tw-text-sm tw-text-[#444444]">
      <div className="tw-font-medium">{t(STATUS[c.status])}</div>
      {c.responseForPatient && <p className="prewrap" dir="auto">{c.responseForPatient}</p>}
      {book && <Link className={btn('p', '!tw-py-1.5 tw-text-xs')} to={`/book?specialty=${c.specialtyKey}`}>{t('Book Appointment')}</Link>}
    </div>
  );
}

function ConfirmEnd({ busy, error, onCancel, onConfirm }: { busy: boolean; error: unknown; onCancel: () => void; onConfirm: () => void }) {
  const { t } = useLang();
  const title = t('End this conversation?');
  return (
    <Overlay label={title} onClose={onCancel}>
      <div className="tw-w-full tw-max-w-md tw-space-y-4 tw-rounded-2xl tw-bg-white tw-p-6 tw-text-[#444444] tw-shadow-2xl">
        <h2 className="tw-text-lg tw-font-medium">{title}</h2>
        <p className="tw-text-sm tw-text-slate-500">{t('You will not be able to send more messages. It will be sent to a doctor for review and stay in your previous chats.')}</p>
        <ErrorNote error={error} />
        <div className="tw-flex tw-justify-end tw-gap-2">
          <Btn k="o" onClick={onCancel}>{t('Keep chatting')}</Btn>
          <Btn k="d" disabled={busy} onClick={onConfirm}>{t('End Conversation')}</Btn>
        </div>
      </div>
    </Overlay>
  );
}

function ChatView({ c, onNew }: { c: Conversation; onNew: () => void }) {
  const { t, lang } = useLang();
  const { user } = useAuth();
  const qc = useQueryClient();
  const names = useNames();
  const end = useRef<HTMLDivElement>(null);
  const [confirming, setConfirming] = useState(false);
  const [unanswered, setUnanswered] = useState<Outgoing | null>(null);
  const k = keys(user?.id);
  const show = (next: Conversation) => { qc.setQueryData(k.one(c.id), next); void qc.invalidateQueries({ queryKey: k.list }); };
  const deliver = async (m: Outgoing) => {
    const r = await aiChatService.send(c.id, m, lang);
    setUnanswered(r.aiAvailable ? null : r.retry);
    show(r.conversation);
  };
  const send = (text: string, attachment?: Attachment) => deliver({ clientMessageId: crypto.randomUUID(), text, attachment });
  const chip = useMutation({ mutationFn: (text: string) => send(text) });
  const retry = useMutation({ mutationFn: (m: Outgoing) => deliver(m) });
  const finish = useMutation({ mutationFn: () => aiChatService.end(c.id, lang), onSuccess: (next) => { setConfirming(false); show(next); } });
  useEffect(() => { void end.current?.scrollIntoView({ behavior: 'smooth', block: 'nearest' }); }, [c.messages.length, c.status]);
  const open = c.status === 'in_progress' && !c.isEmergency;
  return (
    <>
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2 tw-border-b tw-px-4 tw-py-2 tw-text-xs">
        <span className="tw-flex tw-items-center tw-gap-2">
          <span className="tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-[#D2EBE7] tw-px-3 tw-py-1 tw-text-[#444444]" title={t('The specialty stays the same for the whole conversation.')}><Lock size={12} aria-hidden />{names.specialty(c.specialtyKey)}</span>
          <span className="tw-text-slate-500">{t(STATUS[c.status])}</span>
        </span>
        {open && <Btn k="o" cls="!tw-px-3 !tw-py-1 tw-text-xs" disabled={!c.messages.some((m) => m.role === 'patient')} onClick={() => setConfirming(true)}>{t('End Conversation')}</Btn>}
      </div>
      <div className="tw-flex-1 tw-overflow-y-auto">
        <div className="tw-mx-auto tw-w-full tw-max-w-3xl tw-space-y-4 tw-px-4 tw-pb-6">
          <div className="tw-h-2" />
          {c.isEmergency && <EmergencyWarning />}
          <div className="tw-space-y-4" aria-live="polite">{c.messages.map((m) => <Message key={m.id} m={m} />)}</div>
          {c.status !== 'in_progress' && !(c.isEmergency && c.status === 'pending_doctor_review') && <Ended c={c} />}
          <div ref={end} />
        </div>
      </div>
      <div className="tw-mx-auto tw-w-full tw-max-w-3xl tw-space-y-2 tw-px-4 tw-pb-4">
        {open && (
          <>
            {unanswered && (
              <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2 tw-rounded-xl tw-bg-[#F2A93B]/25 tw-p-3 tw-text-sm">
                {t('Your message was saved, but NABD AI did not answer. Try again, keep writing or end the conversation.')}
                <Btn k="o" cls="!tw-px-3 !tw-py-1 tw-text-xs" disabled={retry.isPending} onClick={() => retry.mutate(unanswered)}><RotateCw size={14} aria-hidden />{t('Try again')}</Btn>
              </div>
            )}
            <ErrorNote error={chip.error ?? retry.error} />
            <div className="tw-flex tw-flex-wrap tw-items-center tw-gap-1.5">
              {CHIPS.map((x) => <button key={x} type="button" disabled={chip.isPending} onClick={() => chip.mutate(t(x))} className="tw-rounded-full tw-border tw-border-[#0B8FAC] tw-px-3 tw-py-1 tw-text-xs tw-text-[#0B8FAC]">{t(x)}</button>)}
              <span className="tw-flex-1" />
              <button type="button" onClick={onNew} className="tw-text-xs tw-text-[#0B8FAC] hover:tw-underline">{t('Another specialty? Start a new conversation')}</button>
            </div>
            <ChatComposer placeholder={t('Ask NABD AI about your symptoms…')} onSend={send} />
          </>
        )}
        {c.isEmergency && <div className="tw-text-center tw-text-sm tw-font-medium tw-text-[#E0575B]">{t('This chat has stopped because of a possible emergency.')}</div>}
        {!open && <div className="tw-text-center"><Btn k="o" cls="!tw-py-1.5 tw-text-xs" onClick={onNew}><Plus size={14} aria-hidden />{t('New conversation')}</Btn></div>}
        <div className="tw-text-center tw-text-[11px] tw-text-slate-500">{t('AI can make mistakes and never replaces a doctor.')}</div>
      </div>
      {confirming && <ConfirmEnd busy={finish.isPending} error={finish.error} onCancel={() => { setConfirming(false); finish.reset(); }} onConfirm={() => finish.mutate()} />}
    </>
  );
}

function OpenChat({ id, onNew }: { id: string; onNew: () => void }) {
  const { user } = useAuth();
  const q = useQuery({ queryKey: keys(user?.id).one(id), queryFn: () => aiChatService.get(id) });
  return <Load q={q}>{(c) => <ChatView c={c} onNew={onNew} />}</Load>;
}

export function TriagePage() {
  const { t, dayMonth } = useLang();
  const { user } = useAuth();
  const qc = useQueryClient();
  const names = useNames();
  const [active, setActive] = useState<string | null>(null);
  const [history, setHistory] = useState(false);
  const k = keys(user?.id);
  const list = useQuery({ queryKey: k.list, queryFn: aiChatService.list });
  // Live status from the server, such as a doctor's decision. Stops listening when the page closes.
  useEffect(() => onConversationStatusChanged(() => {
    void qc.invalidateQueries({ queryKey: ['conversations'] });
    void qc.invalidateQueries({ queryKey: ['conversation'] });
  }), [qc]);
  const openChat = (id: string | null) => { setActive(id); setHistory(false); };
  const previous = t('Previous chats');
  return (
    <div className="tw-mx-auto tw-max-w-6xl tw-p-3">
      <PageName>NABD AI</PageName>
      <div className="tw-relative tw-flex tw-h-[calc(100vh-190px)] tw-min-h-[560px] tw-overflow-hidden tw-rounded-2xl tw-border tw-bg-white" onKeyDown={(e) => e.key === 'Escape' && setHistory(false)}>
        {history && <div onClick={() => setHistory(false)} className="tw-absolute tw-inset-0 tw-z-10 tw-bg-black/20" />}
        <aside aria-label={previous} className={`tw-absolute tw-start-0 tw-top-0 tw-z-20 tw-flex tw-h-full tw-w-72 tw-flex-col tw-border-e tw-bg-white tw-shadow-xl tw-transition-[transform,visibility] tw-duration-300 ${history ? 'tw-translate-x-0' : 'tw-invisible ltr:-tw-translate-x-full rtl:tw-translate-x-full'}`}>
          <div className="tw-flex tw-items-center tw-justify-between tw-border-b tw-p-3"><span className="tw-text-sm tw-font-medium">{previous}</span><button type="button" aria-label={t('Close')} onClick={() => setHistory(false)}><X size={18} /></button></div>
          <div className="tw-p-3"><Btn cls="tw-w-full" onClick={() => openChat(null)}><Plus size={16} aria-hidden />{t('New conversation')}</Btn></div>
          <div className="tw-flex-1 tw-space-y-1 tw-overflow-y-auto tw-px-3 tw-pb-3">
            <Load q={list}>
              {(items) => <>{items.map((c) => (
                <button key={c.id} type="button" onClick={() => openChat(c.id)} className={`tw-flex tw-w-full tw-items-start tw-gap-2 tw-rounded-xl tw-px-3 tw-py-2.5 tw-text-start tw-text-sm tw-transition hover:tw-bg-[#7BC1B7]/30 ${c.id === active ? 'tw-bg-[#D2EBE7] tw-text-[#444444]' : ''}`}>
                  {c.isEmergency ? <TriangleAlert size={15} className="tw-mt-0.5 tw-text-[#E0575B]" aria-hidden /> : <MessageCircle size={15} className="tw-mt-0.5" aria-hidden />}
                  <span className="tw-min-w-0">
                    <span className="tw-block tw-truncate">{c.title?.slice(0, 34) || names.specialty(c.specialtyKey)}</span>
                    <span className="tw-block tw-truncate tw-text-[11px] tw-text-slate-500">{names.specialty(c.specialtyKey)} · {dayMonth(c.createdAt)} · {t(STATUS[c.status])}</span>
                  </span>
                </button>
              ))}</>}
            </Load>
          </div>
        </aside>
        <div className="tw-flex tw-min-w-0 tw-flex-1 tw-flex-col">
          <div className="tw-relative tw-flex tw-items-center tw-justify-center tw-border-b tw-px-14 tw-py-3">
            <button type="button" aria-expanded={history} onClick={() => setHistory(true)} title={previous} className="tw-absolute tw-start-3 tw-top-1/2 tw-flex tw-h-9 tw-w-9 -tw-translate-y-1/2 tw-items-center tw-justify-center tw-rounded-full tw-border hover:tw-bg-[#D2EBE7]"><History size={18} aria-hidden /></button>
            <span className="tw-flex tw-items-center tw-gap-2 tw-font-medium tw-text-[#0B8FAC]"><HeartPulse size={20} aria-hidden />NABD AI</span>
          </div>
          <a href="tel:123" className="tw-flex tw-items-center tw-justify-center tw-gap-2 tw-bg-[#E0575B] tw-px-3 tw-py-1.5 tw-text-xs tw-text-white"><TriangleAlert size={14} aria-hidden />{t('Emergency? Call 123 now. This assistant does not diagnose.')}</a>
          {active
            ? <OpenChat key={active} id={active} onNew={() => openChat(null)} />
            : <div className="tw-flex-1 tw-overflow-y-auto"><div className="tw-mx-auto tw-w-full tw-max-w-3xl tw-space-y-4 tw-px-4 tw-py-6"><Picker onStart={(c) => { qc.setQueryData(k.one(c.id), c); void qc.invalidateQueries({ queryKey: k.list }); setActive(c.id); }} /></div></div>}
        </div>
      </div>
    </div>
  );
}
