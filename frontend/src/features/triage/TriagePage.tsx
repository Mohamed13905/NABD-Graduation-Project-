import { useMutation, useQuery } from '@tanstack/react-query';
import { HeartPulse, History, Phone, Plus, TriangleAlert } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { api, type Attachment, type Conversation } from '../../api';
import { useAuth } from '../../app/auth';
import { AttachmentView } from '../../components/Attachment';
import { useNames, useSpecialties } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { SpecialtyIcon } from '../../components/icons';
import { ErrorNote, Load, Modal } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { PatientCaseCard } from './PatientCaseCard';

const CHIPS = [tk('Headache'), tk('Since 3 days'), tk('No allergies')];

function EmergencyBanner() {
  const { t } = useLang();
  return (
    <div className="nabd-emergency d-flex flex-wrap align-items-center justify-content-center gap-2 px-3 py-2 small">
      <TriangleAlert size={16} aria-hidden />
      <span>{t('Emergency? Do not wait for this chat.')}</span>
      <a href="tel:123"><Phone size={14} aria-hidden /> {t('Call 123')}</a>
    </div>
  );
}

function Picker({ onStart }: { onStart: (c: Conversation) => void }) {
  const { t, lang, pick } = useLang();
  const { user } = useAuth();
  const list = useSpecialties();
  const [consent, setConsent] = useState(false);
  const start = useMutation({ mutationFn: (key: string) => api.startConversation(key, lang), onSuccess: onStart });
  const first = user ? pick(user.nameEn, user.nameAr).split(' ')[0] : '';
  return (
    <div className="m-auto text-center w-100" style={{ maxWidth: '46rem' }}>
      <h1 className="h2">{t('Hello, {{name}}', { name: first })}</h1>
      <p className="text-body-secondary">{t('Choose a specialty to start. Only that specialty’s approved information is used.')}</p>
      <div className="form-check d-inline-block text-start mb-3">
        <input id="consent" type="checkbox" className="form-check-input" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
        <label htmlFor="consent" className="form-check-label">{t('I agree that an AI service processes my messages, and that a doctor reviews them.')}</label>
      </div>
      <ErrorNote error={start.error} />
      <Load q={list}>
        {(items) => (
          <div className="row row-cols-2 row-cols-md-3 g-3 mt-1">
            {items.filter((s) => s.aiEnabled).map((s) => (
              <div key={s.key} className="col">
                <button type="button" className="nabd-choice" disabled={!s.isActive || !consent || start.isPending} onClick={() => start.mutate(s.key)}>
                  <SpecialtyIcon name={s.icon} />
                  <div className="mt-2 fw-medium">{pick(s.nameEn, s.nameAr)}</div>
                  {!s.isActive && <small>{t('Unavailable')}</small>}
                </button>
              </div>
            ))}
          </div>
        )}
      </Load>
    </div>
  );
}

function ChatView({ c }: { c: Conversation }) {
  const { t, lang } = useLang();
  const end = useRef<HTMLDivElement>(null);
  const cases = useQuery({ queryKey: ['my-cases'], queryFn: api.myCases });
  const submit = useMutation({ mutationFn: () => api.submitConversation(c.id, lang) });
  const chip = useMutation({ mutationFn: (text: string) => api.sendMessage(c.id, text, lang) });
  const send = async (text: string, attachment?: Attachment) => {
    await api.sendMessage(c.id, text, lang, attachment);
  };
  useEffect(() => { void end.current?.scrollIntoView({ block: 'end' }); }, [c.messages.length, c.status]);
  const mine = cases.data?.find((x) => x.id === c.caseId);
  const canSubmit = c.messages.some((m) => m.role === 'patient');
  return (
    <>
      <div className="nabd-chat-log" aria-live="polite">
        {c.messages.map((m) => (
          <div key={m.id} className={`bubble ${m.role === 'patient' ? 'mine' : ''} ${m.kind === 'emergency' ? 'danger' : ''}`} role={m.kind === 'emergency' ? 'alert' : undefined}>
            {m.attachment && <AttachmentView a={m.attachment} />}
            {m.text && <div className="prewrap" dir="auto">{m.text}</div>}
            {m.kind === 'emergency' && <a className="btn btn-light mt-2 fw-bold text-danger" href="tel:123"><Phone size={16} aria-hidden /> {t('Call 123')}</a>}
          </div>
        ))}
        {mine && <PatientCaseCard c={mine} />}
        <div ref={end} />
      </div>
      <div className="border-top p-3 d-flex flex-column gap-2">
        {c.status === 'Open' && (
          <>
            <ErrorNote error={submit.error ?? chip.error} />
            <div className="d-flex flex-wrap align-items-center gap-2">
              {CHIPS.map((x) => <button key={x} type="button" className="btn btn-sm btn-outline-primary" disabled={chip.isPending} onClick={() => chip.mutate(t(x))}>{t(x)}</button>)}
              <button type="button" className={`btn btn-sm ms-auto ${c.isComplete ? 'btn-success' : 'btn-outline-success'}`} disabled={!canSubmit || submit.isPending} onClick={() => submit.mutate()}>{t('Send case to doctor')}</button>
            </div>
            <ChatComposer placeholder={t('Describe your symptoms…')} onSend={send} />
            <small className="text-center text-body-secondary">{t('This assistant does not diagnose. A doctor reviews your case before you see any assessment.')}</small>
          </>
        )}
        {c.status === 'EmergencyLocked' && <strong className="text-center text-danger-emphasis">{t('This chat has stopped because of a possible emergency.')}</strong>}
        {c.status === 'Submitted' && <span className="text-center">{t('Your case was sent. You can follow it here or in your records.')}</span>}
      </div>
    </>
  );
}

export function TriagePage() {
  const { t, date } = useLang();
  const names = useNames();
  const [active, setActive] = useState<string | null>(null);
  const [history, setHistory] = useState(false);
  const list = useQuery({ queryKey: ['conversations'], queryFn: api.conversations });
  const current = list.data?.find((c) => c.id === active);
  return (
    <div className="container-xl py-3">
      <div className="nabd-chat">
        <div className="d-flex align-items-center gap-2 border-bottom px-3 py-2">
          <strong className="d-flex align-items-center gap-2 me-auto"><HeartPulse size={20} aria-hidden />{current ? names.specialty(current.specialtyKey) : t('NABD AI triage')}</strong>
          <button type="button" className="btn btn-sm btn-outline-secondary" onClick={() => setHistory(true)}><History size={16} aria-hidden /> {t('Previous chats')}</button>
          {current && <button type="button" className="btn btn-sm btn-outline-primary" onClick={() => setActive(null)}><Plus size={16} aria-hidden /> {t('New')}</button>}
        </div>
        <EmergencyBanner />
        {current
          ? <ChatView key={current.id} c={current} />
          : <div className="nabd-chat-log"><Picker onStart={(c) => void list.refetch().then(() => setActive(c.id))} /></div>}
      </div>
      {history && (
        <Modal title={t('Previous chats')} onClose={() => setHistory(false)}>
          <Load q={list}>
            {(items) => items.length === 0 ? <p className="mb-0">{t('No previous chats yet.')}</p> : (
              <div className="list-group list-group-flush">
                {items.map((c) => (
                  <button key={c.id} type="button" className="list-group-item list-group-item-action" onClick={() => { setActive(c.id); setHistory(false); }}>
                    <span className="d-flex justify-content-between gap-2"><strong>{names.specialty(c.specialtyKey)}</strong><small>{date(c.createdAt)}</small></span>
                    <span className="d-block text-truncate" dir="auto">{c.messages.find((m) => m.role === 'patient')?.text || t('New conversation')}</span>
                  </button>
                ))}
              </div>
            )}
          </Load>
          <Link to="/records" className="btn btn-link px-0 mt-2">{t('See my reviewed cases')}</Link>
        </Modal>
      )}
    </div>
  );
}
