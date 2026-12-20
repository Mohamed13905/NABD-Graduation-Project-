import { useMutation, useQuery } from '@tanstack/react-query';
import { HeartPulse, History, MessageCircle, Phone, Plus, Sparkles, TriangleAlert, X } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { api, type Attachment, type Conversation, type TriageMessage } from '../../api';
import { useAuth } from '../../app/auth';
import { Bubble } from '../../components/Attachment';
import { useSpecialties } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { SpecialtyIcon } from '../../components/icons';
import { Btn, ErrorNote, Load, PageName, Unavailable } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { PatientCaseCard } from './PatientCaseCard';

const CHIPS = [tk('Chest pain'), tk('Headache'), tk('Since 3 days'), tk('No allergies')];

function Picker({ onStart }: { onStart: (c: Conversation) => void }) {
  const { t, lang, pick } = useLang();
  const { user } = useAuth();
  const list = useSpecialties();
  const [consent, setConsent] = useState(false);
  const start = useMutation({ mutationFn: (key: string) => api.startConversation(key, lang), onSuccess: onStart });
  const first = user ? pick(user.nameEn, user.nameAr).split(' ')[0] : '';
  return (
    <div className="tw-space-y-6 tw-py-8 tw-text-center">
      <div className="tw-bg-gradient-to-r tw-from-[#0B8FAC] tw-to-[#7BC1B7] tw-bg-clip-text tw-text-4xl tw-font-medium tw-text-transparent">{t('Hello, {{name}}', { name: first })}</div>
      <div className="tw-text-slate-500">{t('Choose a specialty to start your triage conversation')}</div>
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
    <div className="tw-flex tw-items-start tw-gap-3" role={red ? 'alert' : undefined}>
      <span className={`tw-mt-0.5 tw-flex tw-h-8 tw-w-8 tw-shrink-0 tw-items-center tw-justify-center tw-rounded-full tw-text-white ${red ? 'tw-bg-[#E0575B]' : 'tw-bg-[#0B8FAC]'}`}>{red ? <TriangleAlert size={16} aria-hidden /> : <Sparkles size={16} aria-hidden />}</span>
      <div dir="auto" className={`prewrap tw-pt-1 tw-text-sm tw-leading-7 ${red ? 'tw-rounded-xl tw-bg-[#E0575B]/10 tw-px-3 tw-py-2 tw-text-[#E0575B]' : ''}`}>
        {m.text}
        {red && <div><a className="tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-[#E0575B] tw-px-3 tw-py-1 tw-text-xs tw-text-white" href="tel:123"><Phone size={14} aria-hidden />{t('Call 123')}</a></div>}
      </div>
    </div>
  );
}

function ChatView({ c }: { c: Conversation }) {
  const { t, lang } = useLang();
  const end = useRef<HTMLDivElement>(null);
  const cases = useQuery({ queryKey: ['my-cases'], queryFn: api.myCases });
  const submit = useMutation({ mutationFn: () => api.submitConversation(c.id, lang) });
  const chip = useMutation({ mutationFn: (text: string) => api.sendMessage(c.id, text, lang) });
  const send = async (text: string, attachment?: Attachment) => { await api.sendMessage(c.id, text, lang, attachment); };
  useEffect(() => { void end.current?.scrollIntoView({ behavior: 'smooth', block: 'nearest' }); }, [c.messages.length, c.status]);
  const mine = cases.data?.find((x) => x.id === c.caseId);
  return (
    <>
      <div className="tw-flex-1 tw-overflow-y-auto"><div className="tw-mx-auto tw-w-full tw-max-w-3xl tw-space-y-4 tw-px-4 tw-py-6" aria-live="polite">{c.messages.map((m) => <Message key={m.id} m={m} />)}{mine && <PatientCaseCard c={mine} />}<div ref={end} /></div></div>
      <div className="tw-mx-auto tw-w-full tw-max-w-3xl tw-space-y-2 tw-px-4 tw-pb-4">
        {c.status === 'Open' && (
          <>
            <ErrorNote error={submit.error ?? chip.error} />
            <div className="tw-flex tw-flex-wrap tw-items-center tw-gap-1.5">
              {CHIPS.map((x) => <button key={x} type="button" disabled={chip.isPending} onClick={() => chip.mutate(t(x))} className="tw-rounded-full tw-border tw-border-[#0B8FAC] tw-px-3 tw-py-1 tw-text-xs tw-text-[#0B8FAC]">{t(x)}</button>)}
              <span className="tw-flex-1" />
              <Btn k="g" cls="!tw-px-4 !tw-py-1.5 tw-text-xs" disabled={!c.messages.some((m) => m.role === 'patient') || submit.isPending} onClick={() => submit.mutate()}>{t('Send Case to Doctor')}</Btn>
            </div>
            <ChatComposer placeholder={t('Ask NABD AI about your symptoms…')} onSend={send} />
          </>
        )}
        {c.status === 'EmergencyLocked' && <div className="tw-text-center tw-text-sm tw-font-medium tw-text-[#E0575B]">{t('This chat has stopped because of a possible emergency.')}</div>}
        <div className="tw-text-center tw-text-[11px] tw-text-slate-500">{t('AI can make mistakes and never replaces a doctor.')}</div>
      </div>
    </>
  );
}

export function TriagePage() {
  const { t } = useLang();
  const [active, setActive] = useState<string | null>(null);
  const [history, setHistory] = useState(false);
  const list = useQuery({ queryKey: ['conversations'], queryFn: api.conversations });
  const current = list.data?.find((c) => c.id === active);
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
                <button key={c.id} type="button" onClick={() => openChat(c.id)} className={`tw-flex tw-w-full tw-items-center tw-gap-2 tw-rounded-xl tw-px-3 tw-py-2.5 tw-text-start tw-text-sm tw-transition hover:tw-bg-[#7BC1B7]/30 ${c.id === active ? 'tw-bg-[#D2EBE7] tw-text-[#444444]' : ''}`}>
                  <MessageCircle size={15} aria-hidden /><span className="tw-truncate">{c.messages.find((m) => m.role === 'patient')?.text.slice(0, 34) || t('New conversation')}</span>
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
          {current
            ? <ChatView key={current.id} c={current} />
            : <div className="tw-flex-1 tw-overflow-y-auto"><div className="tw-mx-auto tw-w-full tw-max-w-3xl tw-space-y-4 tw-px-4 tw-py-6"><Picker onStart={(c) => void list.refetch().then(() => setActive(c.id))} /></div></div>}
        </div>
      </div>
    </div>
  );
}
