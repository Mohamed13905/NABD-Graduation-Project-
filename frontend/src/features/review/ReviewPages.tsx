import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { CalendarPlus, Check, Link as LinkIcon, PenLine, TriangleAlert } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import type { ReviewAction, ReviewCase } from '../../api';
import { Bubble } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { StatusBadge } from '../../components/conversationStatus';
import { Btn, Card, ErrorNote, Load, Muted, PageName, Tag, toast } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { doctorReviewService } from '../../services/doctorReviewService';
import { PatientLink } from '../records/PatientDrawer';
import { CaseTitle, Emergency, kindOf } from './caseLabels';
import { DoctorHeading } from './OverviewPage';

export const isOpen = (c: ReviewCase) => c.state === 'pending_doctor_review';

/** Query keys of the AI Review list and of one item. */
export const REVIEWS = ['reviews'];
const one = (id: string) => ['review', id];

/** What the patient receives for each action, word for word. The demo API sends the same text. */
export const PATIENT_NOTICE: Record<ReviewAction, string> = {
  confirm: tk('Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.'),
  edit: tk("Your conversation has been reviewed by the doctor. Please find the doctor's updated response below."),
  'request-appointment': tk('After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. Please proceed to the appointment booking section to select a suitable date and time.'),
};

const DONE: Record<ReviewAction, string> = {
  confirm: tk('AI response confirmed and sent to the patient'),
  edit: tk('Your edited response was sent to the patient'),
  'request-appointment': tk('Appointment request sent to the patient'),
};

function Meta({ c }: { c: ReviewCase }) {
  const { t, dayMonth, time } = useLang();
  const names = useNames();
  return (
    <div className="tw-flex tw-flex-wrap tw-gap-x-3 tw-gap-y-0.5 tw-text-xs tw-text-slate-500">
      <span>{t('Patient ID')}: <bdi className="tw-font-mono">{c.patientId}</bdi></span>
      <span>{t('Conversation ID')}: <bdi className="tw-font-mono">{c.conversationId ?? '—'}</bdi></span>
      <span>{names.specialty(c.specialtyKey)}</span>
      <span>{dayMonth(c.createdAt)} · {time(c.createdAt)}</span>
    </div>
  );
}

export function ReviewPage() {
  const { t } = useLang();
  const navigate = useNavigate();
  const q = useQuery({ queryKey: REVIEWS, queryFn: doctorReviewService.list });
  return (
    <div className="tw-space-y-4">
      <DoctorHeading />
      <Card>
        <Load q={q}>
          {(all) => (
            <>
              <div className="tw-mb-2 tw-flex tw-items-center tw-justify-between tw-font-medium">{t('AI Review Queue')}<Tag c="tw-bg-[#E0575B] tw-text-white">{all.filter(isOpen).length}</Tag></div>
              {!all.length && <Muted>{t('Nothing to review.')}</Muted>}
              {all.map((c) => (
                <div key={c.id} className="tw-mb-2 tw-space-y-1 tw-rounded-xl tw-border tw-p-3 tw-text-sm">
                  <div className="tw-flex tw-items-center tw-justify-between"><span className="tw-font-medium"><PatientLink id={c.patientId} nameEn={c.patientNameEn} nameAr={c.patientNameAr} /></span><span className="tw-flex tw-items-center tw-gap-2 tw-text-xs tw-text-slate-500"><Emergency c={c} />{t(kindOf(c))}</span></div>
                  <Meta c={c} />
                  <div className="tw-flex tw-items-center tw-justify-between"><StatusBadge status={c.state} /><Btn k="o" cls="!tw-py-1" onClick={() => void navigate(`/doctor/review/${c.id}`)}>{t('Open case')}</Btn></div>
                </div>
              ))}
            </>
          )}
        </Load>
      </Card>
    </div>
  );
}

const Section = ({ title, children }: { title: string; children: ReactNode }) => <Card><div className="tw-mb-2 tw-font-medium">{title}</div>{children}</Card>;

/** The whole conversation, both sides, in order. */
function Transcript({ c }: { c: ReviewCase }) {
  const { t, time } = useLang();
  const [source, setSource] = useState('');
  if (!c.messages.length) return null;
  return (
    <Section title={t('Conversation transcript')}>
      <ol className="tw-space-y-2 tw-text-sm">
        {c.messages.map((m, i) => (
          <li key={m.id} className={`tw-rounded-lg tw-p-2 ${m.role === 'patient' ? 'tw-bg-[#D2EBE7] tw-text-[#444444]' : m.kind === 'emergency' ? 'tw-bg-[#E0575B]/10 tw-text-[#E0575B]' : 'tw-bg-[#F8FAFC]'}`}>
            <div className="tw-mb-0.5 tw-flex tw-items-center tw-justify-between tw-text-[11px] tw-text-slate-500">
              <span>{m.role === 'patient' ? t('Patient') : 'NABD AI'} · {time(m.at)}</span>
              {m.role === 'patient' && <button type="button" onClick={() => setSource(`Chat message #${i + 1} · ${time(m.at)}`)} className="tw-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-white tw-px-2 tw-py-0.5"><LinkIcon size={11} aria-hidden />{t('Source')}</button>}
            </div>
            {m.text && <p className="prewrap" dir="auto">{m.text}</p>}
            {m.attachment && <Bubble attachment={m.attachment} />}
          </li>
        ))}
      </ol>
      {source && <div className="tw-mt-2 tw-rounded-lg tw-bg-[#333333] tw-p-2 tw-text-xs tw-text-white">{source} <button type="button" className="tw-ms-2 tw-underline" onClick={() => setSource('')}>{t('close')}</button></div>}
    </Section>
  );
}

function Labs({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  const flags = { high: [t('HIGH'), 'tw-text-[#E0575B] tw-font-medium'], normal: [t('Normal'), 'tw-text-[#2FB67C]'], missing: [t('Not extracted'), 'tw-text-[#F2A93B]'] };
  return (
    <Section title={t('Lab Draft Review')}>
      <table className="tw-w-full tw-text-sm">
        <thead className="tw-text-xs tw-text-slate-500"><tr><th className="tw-text-start">{t('Test')}</th><th>{t('Value')}</th><th>{t('Ref')}</th><th>{t('Flag')}</th></tr></thead>
        <tbody className="tw-text-center">{c.labs?.map((r) => <tr key={r.test} className="tw-border-t"><td className="tw-text-start">{r.test}</td><td>{r.value}</td><td>{r.ref}</td><td className={flags[r.flag][1]}>{flags[r.flag][0]}</td></tr>)}</tbody>
      </table>
      <div className="tw-mt-2 tw-text-[11px] tw-text-slate-500">{t('Flags come from a deterministic rule engine. Missing values are never inferred.')}</div>
    </Section>
  );
}

const TEXTAREA = 'tw-w-full tw-rounded-lg tw-border tw-p-2 tw-text-sm';

/** The patient's message for an action, shown before the doctor sends it. */
function Notice({ action }: { action: ReviewAction }) {
  const { t } = useLang();
  return <div className="tw-rounded-lg tw-bg-[#F8FAFC] tw-p-2 tw-text-xs tw-text-slate-500">{t('The patient will be notified:')} <q dir="auto">{t(PATIENT_NOTICE[action])}</q></div>;
}

function Actions({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  const qc = useQueryClient();
  const [mode, setMode] = useState<ReviewAction | null>(null);
  const [edited, setEdited] = useState(c.draft);
  const [reason, setReason] = useState('');
  const act = useMutation({
    mutationFn: (action: ReviewAction) =>
      action === 'confirm' ? doctorReviewService.confirm(c.id, c.rowVersion)
        : action === 'edit' ? doctorReviewService.edit(c.id, c.rowVersion, edited)
          : doctorReviewService.requestAppointment(c.id, c.rowVersion, reason),
    onSuccess: (next, action) => {
      qc.setQueryData(one(c.id), next);
      void qc.invalidateQueries({ queryKey: REVIEWS });
      setMode(null);
      toast(t(DONE[action]));
    },
  });
  const open = (m: ReviewAction) => { act.reset(); setEdited(c.draft); setReason(''); setMode(mode === m ? null : m); };
  const busy = act.isPending;
  const unchanged = !edited.trim() || edited.trim() === c.draft.trim();
  return (
    <Card cls="tw-space-y-3">
      <div className="tw-font-medium">{t('Doctor decision')}</div>
      <div className="tw-flex tw-flex-wrap tw-gap-2">
        <Btn k={mode === 'confirm' ? 'g' : 'o'} disabled={busy || !c.draft.trim()} aria-expanded={mode === 'confirm'} onClick={() => open('confirm')}><Check size={16} aria-hidden />{t('Confirm AI Response')}</Btn>
        <Btn k={mode === 'edit' ? 'p' : 'o'} disabled={busy} aria-expanded={mode === 'edit'} onClick={() => open('edit')}><PenLine size={16} aria-hidden />{t('Edit AI Response')}</Btn>
        <Btn k={mode === 'request-appointment' ? 'p' : 'o'} disabled={busy} aria-expanded={mode === 'request-appointment'} onClick={() => open('request-appointment')}><CalendarPlus size={16} aria-hidden />{t('Request Patient Appointment')}</Btn>
      </div>
      {!c.draft.trim() && <Muted>{t('There is no AI response to confirm. Edit it to write the patient’s response.')}</Muted>}
      {mode === 'confirm' && (
        <div className="tw-space-y-2 tw-border-t tw-pt-3">
          <div className="tw-text-sm">{t('The AI response will be sent to the patient exactly as written above.')}</div>
          <Notice action="confirm" />
          <Btn k="g" disabled={busy} onClick={() => act.mutate('confirm')}>{t('Confirm and send')}</Btn>
        </div>
      )}
      {mode === 'edit' && (
        <div className="tw-space-y-2 tw-border-t tw-pt-3">
          <div className="tw-text-xs tw-text-slate-500">{t('Original AI response (reference only, not sent)')}</div>
          <p className="prewrap tw-rounded-lg tw-bg-[#F8FAFC] tw-p-2 tw-text-sm tw-text-slate-500" dir="auto">{c.draft || '—'}</p>
          <label className="tw-block tw-text-xs tw-text-slate-500" htmlFor="edited-response">{t('Your response to the patient')}</label>
          <textarea id="edited-response" rows={6} dir="auto" className={TEXTAREA} value={edited} onChange={(e) => setEdited(e.target.value)} />
          <Notice action="edit" />
          <Btn disabled={busy || unchanged} onClick={() => act.mutate('edit')}>{t('Send edited response')}</Btn>
        </div>
      )}
      {mode === 'request-appointment' && (
        <div className="tw-space-y-2 tw-border-t tw-pt-3">
          <label className="tw-block tw-text-xs tw-text-slate-500" htmlFor="appointment-reason">{t('Reason for the appointment (staff only)')}</label>
          <textarea id="appointment-reason" rows={3} dir="auto" className={TEXTAREA} value={reason} onChange={(e) => setReason(e.target.value)} />
          <Notice action="request-appointment" />
          <Btn disabled={busy || !reason.trim()} onClick={() => act.mutate('request-appointment')}>{t('Send appointment request')}</Btn>
        </div>
      )}
      <ErrorNote error={act.error} />
    </Card>
  );
}

const DECIDED: Record<ReviewAction, string> = {
  confirm: tk('Confirmed the AI response'),
  edit: tk('Edited the AI response'),
  'request-appointment': tk('Requested an appointment'),
};

function Decision({ c }: { c: ReviewCase }) {
  const { t, dayMonth, time } = useLang();
  const names = useNames();
  if (!c.decision) return null;
  return (
    <Section title={t('Doctor decision')}>
      <div className="tw-text-sm">{t(DECIDED[c.decision.action])} · {names.doctor(c.decision.doctorId)} · {dayMonth(c.decision.at)} {time(c.decision.at)}</div>
      {c.decision.reason && <p className="prewrap tw-mt-1 tw-text-sm" dir="auto">{t('Reason')}: {c.decision.reason}</p>}
    </Section>
  );
}

function CaseView({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  return (
    <>
      <PageName><CaseTitle c={c} /></PageName>
      <Card>
        <div className="tw-flex tw-flex-wrap tw-items-start tw-justify-between tw-gap-2">
          <div className="tw-space-y-1"><div className="tw-text-lg tw-font-medium"><PatientLink id={c.patientId} nameEn={c.patientNameEn} nameAr={c.patientNameAr} /></div><div className="tw-text-xs tw-text-slate-500">{t(kindOf(c))} · <CaseTitle c={c} /></div><Meta c={c} /></div>
          <span className="tw-flex tw-items-center tw-gap-2"><Emergency c={c} /><StatusBadge status={c.state} /></span>
        </div>
      </Card>
      {c.warningSigns.length > 0 && (
        <div role="alert" className="tw-rounded-2xl tw-border tw-border-[#E0575B] tw-bg-[#E0575B]/10 tw-p-4 tw-text-sm tw-text-[#E0575B]">
          <div className="tw-mb-1 tw-flex tw-items-center tw-gap-2 tw-font-medium"><TriangleAlert size={16} aria-hidden />{t('Warning signs and risk indicators')}</div>
          <ul className="tw-list-disc tw-ps-5">{c.warningSigns.map((w) => <li key={w} dir="auto">{w}</li>)}</ul>
        </div>
      )}
      <Section title={t('AI summary')}><p className="prewrap tw-text-sm" dir="auto">{c.summary || '—'}</p></Section>
      {c.labs && <Labs c={c} />}
      {c.assessment && <Section title={t('AI preliminary assessment')}><p className="prewrap tw-text-sm" dir="auto">{c.assessment}</p></Section>}
      <Section title={c.assessment ? t('Original AI response (for the patient)') : t('AI preliminary assessment (original AI response)')}>
        <p className="prewrap tw-text-sm" dir="auto">{c.draft || t('No draft was written for this case.')}</p>
        {c.sources.length > 0 && <ul className="tw-mt-2 tw-space-y-1 tw-border-t tw-pt-2 tw-text-xs tw-text-slate-500">{c.sources.map((s, i) => <li key={i} dir="auto">{s.fileName}: {s.excerpt}</li>)}</ul>}
      </Section>
      {c.editedResponse && <Section title={t('Doctor’s edited response (sent to the patient)')}><p className="prewrap tw-text-sm" dir="auto">{c.editedResponse}</p></Section>}
      <Section title={t('AI recommendations')}>{c.recommendations.length ? <ul className="tw-list-disc tw-space-y-1 tw-ps-5 tw-text-sm">{c.recommendations.map((r) => <li key={r} dir="auto">{r}</li>)}</ul> : <Muted>—</Muted>}</Section>
      <Transcript c={c} />
      {c.attachments.length > 0 && <Card cls="tw-space-y-2"><div className="tw-font-medium">{t('Patient attachments')}</div>{c.attachments.map((a) => <Bubble key={a.id} attachment={a} />)}</Card>}
      <Decision c={c} />
      {isOpen(c) && <Actions key={c.rowVersion} c={c} />}
    </>
  );
}

export function CasePage() {
  const { id = '' } = useParams();
  const { t } = useLang();
  const q = useQuery({ queryKey: one(id), queryFn: () => doctorReviewService.get(id) });
  return (
    <div className="tw-mx-auto tw-max-w-3xl tw-space-y-3">
      <Link to="/doctor/review" className="tw-text-sm tw-font-medium tw-text-[#0B8FAC]">← {t('Back')}</Link>
      <Load q={q}>{(c) => <CaseView c={c} />}</Load>
    </div>
  );
}
