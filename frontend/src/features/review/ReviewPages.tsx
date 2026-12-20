import { useMutation, useQuery } from '@tanstack/react-query';
import { Check, Link as LinkIcon, X } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { api, type ReviewCase } from '../../api';
import type { CaseAction } from '../../api/mock/caseMachine';
import { useAuth } from '../../app/auth';
import { Bubble } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { Btn, Card, Draft, ErrorNote, Load, Muted, PageName, Tag, toast } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { PatientLink } from '../records/PatientDrawer';
import { CaseStatus, CaseStatusText, CaseTitle, Emergency, kindOf } from './caseLabels';
import { DoctorHeading } from './OverviewPage';

export const isOpen = (c: ReviewCase) => c.state === 'PendingReview' || c.state === 'InReview';

export function ReviewPage() {
  const { t } = useLang();
  const navigate = useNavigate();
  const q = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  return (
    <div className="tw-space-y-4">
      <DoctorHeading />
      <Card>
        <Load q={q}>
          {(all) => (
            <>
              <div className="tw-mb-2 tw-flex tw-items-center tw-justify-between tw-font-medium">{t('AI Review Queue')}<Tag c="tw-bg-[#E0575B] tw-text-white">{all.filter(isOpen).length}</Tag></div>
              {!all.length && <Muted>{t('Nothing to review.')}</Muted>}
              {[...all.filter(isOpen), ...all.filter((c) => !isOpen(c))].map((c) => (
                <div key={c.id} className="tw-mb-2 tw-rounded-xl tw-border tw-p-3 tw-text-sm">
                  <div className="tw-flex tw-items-center tw-justify-between"><b><PatientLink id={c.patientId} nameEn={c.patientNameEn} nameAr={c.patientNameAr} /></b><span className="tw-flex tw-items-center tw-gap-2 tw-text-xs tw-text-slate-500"><Emergency c={c} />{kindOf(c)}</span></div>
                  <div className="tw-text-xs tw-text-slate-600"><CaseTitle c={c} /></div>
                  <div className="tw-mt-1 tw-flex tw-items-center tw-justify-between">{isOpen(c) ? <Draft /> : <CaseStatusText c={c} />}<Btn k="o" cls="!tw-py-1" onClick={() => void navigate(`/doctor/review/${c.id}`)}>{t('Open case')}</Btn></div>
                </div>
              ))}
            </>
          )}
        </Load>
      </Card>
    </div>
  );
}

const DONE: Record<CaseAction, string> = {
  claim: tk('You are reviewing this case'),
  approve: tk('Released to the patient'),
  'release-edited': tk('Released to the patient'),
  'request-appointment': tk('Visit request sent to the patient'),
  reject: tk('Case closed. The patient sees a neutral message.'),
};

/** What the patient said, line by line, each with its source message. */
function Briefing({ c }: { c: ReviewCase }) {
  const { t, time } = useLang();
  const [source, setSource] = useState('');
  const lines = c.messages.map((m, i) => ({ m, n: i + 1 })).filter(({ m }) => m.role === 'patient' && m.text);
  return (
    <Card>
      <div className="tw-mb-2 tw-font-medium">{t('AI Patient Briefing')}</div>
      <p className="prewrap tw-mb-2 tw-text-sm" dir="auto">{c.summary}</p>
      {lines.map(({ m, n }) => (
        <div key={m.id} className="tw-mb-2 tw-flex tw-items-start tw-justify-between tw-gap-2 tw-text-sm"><span>{t('Patient reports: ')}<bdi>{m.text}</bdi></span><button type="button" onClick={() => setSource(`Chat message #${n} · ${time(m.at)}`)} className="tw-flex tw-shrink-0 tw-items-center tw-gap-1 tw-rounded-full tw-bg-[#D2EBE7] tw-px-2 tw-py-0.5 tw-text-[11px] tw-font-semibold"><LinkIcon size={11} aria-hidden />{t('Source')}</button></div>
      ))}
      {source && <div className="tw-mt-2 tw-rounded-lg tw-bg-[#333333] tw-p-2 tw-text-xs tw-text-white">{source} <button type="button" className="tw-ms-2 tw-underline" onClick={() => setSource('')}>{t('close')}</button></div>}
    </Card>
  );
}

function Labs({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  const flags = { high: [t('HIGH'), 'tw-text-[#E0575B] tw-font-medium'], normal: [t('Normal'), 'tw-text-[#2FB67C]'], missing: [t('Not extracted'), 'tw-text-[#F2A93B]'] };
  return (
    <Card>
      <div className="tw-mb-2 tw-font-medium">{t('Lab Draft Review')}</div>
      <table className="tw-w-full tw-text-sm">
        <thead className="tw-text-xs tw-text-slate-500"><tr><th className="tw-text-start">{t('Test')}</th><th>{t('Value')}</th><th>{t('Ref')}</th><th>{t('Flag')}</th></tr></thead>
        <tbody className="tw-text-center">{c.labs?.map((r) => <tr key={r.test} className="tw-border-t"><td className="tw-text-start">{r.test}</td><td>{r.value}</td><td>{r.ref}</td><td className={flags[r.flag][1]}>{flags[r.flag][0]}</td></tr>)}</tbody>
      </table>
      <div className="tw-mt-2 tw-text-[11px] tw-text-slate-500">{t('Flags come from a deterministic rule engine. Missing values are never inferred.')}</div>
    </Card>
  );
}

function DraftCard({ c, children }: { c: ReviewCase; children?: ReactNode }) {
  const { t } = useLang();
  return (
    <Card>
      <div className="tw-mb-2 tw-font-medium">{c.kind === 'Upload' ? t('Radiology Draft') : t('AI draft')}</div>
      {children ?? <p className="prewrap tw-text-sm" dir="auto">{c.releasedText || c.draft || (c.kind === 'Upload' ? c.summary : t('No draft was written for this case.'))}</p>}
      {c.sources.length > 0 && <ul className="tw-mt-2 tw-space-y-1 tw-border-t tw-pt-2 tw-text-xs tw-text-slate-500">{c.sources.map((s, i) => <li key={i} dir="auto">{s.fileName}: {s.excerpt}</li>)}</ul>}
    </Card>
  );
}

const TEXTAREA = 'tw-w-full tw-rounded-lg tw-border tw-p-2 tw-text-sm';

function CaseView({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const [mode, setMode] = useState<'edit' | 'reject' | null>(null);
  const [text, setText] = useState('');
  const act = useMutation({
    mutationFn: (v: { action: CaseAction; text?: string }) => api.caseAction(c.id, v.action, c.rowVersion, v.text),
    onSuccess: (_, v) => { setMode(null); toast(t(DONE[v.action])); },
  });
  const toggle = (m: 'edit' | 'reject') => { setText(m === 'edit' ? c.draft : ''); setMode(mode === m ? null : m); };
  const mine = c.state === 'InReview' && c.claimedBy === user?.doctorId;
  const off = act.isPending;
  const box = (label: string) => <textarea aria-label={label} placeholder={label} rows={5} dir="auto" className={TEXTAREA} value={text} onChange={(e) => setText(e.target.value)} />;
  return (
    <>
      <PageName><CaseTitle c={c} /></PageName>
      <Card><div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2"><div><div className="tw-text-lg tw-font-medium"><PatientLink id={c.patientId} nameEn={c.patientNameEn} nameAr={c.patientNameAr} /></div><div className="tw-text-xs tw-text-slate-500">{kindOf(c)} · <CaseTitle c={c} /></div></div><span className="tw-flex tw-items-center tw-gap-2"><Emergency c={c} /><CaseStatus c={c} /></span></div></Card>
      {c.kind === 'Triage' && <Briefing c={c} />}
      {c.attachments.length > 0 && <Card cls="tw-space-y-2"><div className="tw-font-medium">{t('Patient attachments')}</div>{c.attachments.map((a) => <Bubble key={a.id} attachment={a} />)}</Card>}
      {isOpen(c) && !c.draft && !c.labs && <div className="tw-rounded-xl tw-bg-[#F2A93B]/25 tw-p-3 tw-text-sm">{t('Review Flag: no model output. Edit the note before releasing it.')}</div>}
      {c.labs && <Labs c={c} />}
      {(!c.labs || mode === 'edit' || c.releasedText) && <DraftCard c={c}>{mode === 'edit' ? box(t('Text the patient will receive')) : undefined}</DraftCard>}
      {mode === 'reject' && <Card>{box(t('Internal reason (the patient does not see it)'))}</Card>}
      {c.rejectReason && <Card><div className="tw-mb-2 tw-font-medium">{t('Internal reason (the patient does not see it)')}</div><p className="prewrap tw-text-sm" dir="auto">{c.rejectReason}</p></Card>}
      <ErrorNote error={act.error} />
      {c.state === 'PendingReview' && <Btn disabled={off} onClick={() => act.mutate({ action: 'claim' })}>{t('Start review')}</Btn>}
      {c.state === 'InReview' && !mine && <Muted>{t('This case is being reviewed by {{name}}.', { name: names.doctor(c.claimedBy ?? '') })}</Muted>}
      {mine && (
        <div className="tw-flex tw-flex-wrap tw-gap-2">
          <Btn k="g" disabled={off || mode === 'reject' || (mode === 'edit' ? !text.trim() : !c.draft)} onClick={() => act.mutate(mode === 'edit' ? { action: 'release-edited', text } : { action: 'approve' })}><Check size={16} aria-hidden />{t('Approve & Release to Patient')}</Btn>
          <Btn k="o" disabled={off} onClick={() => toggle('edit')}>{mode === 'edit' ? t('Cancel edit') : t('Edit')}</Btn>
          <Btn k="o" disabled={off} onClick={() => act.mutate({ action: 'request-appointment' })}>{t('Request a visit')}</Btn>
          <Btn k="d" disabled={off || (mode === 'reject' && !text.trim())} onClick={() => (mode === 'reject' ? act.mutate({ action: 'reject', text }) : toggle('reject'))}><X size={16} aria-hidden />{mode === 'reject' ? t('Confirm rejection') : t('Reject')}</Btn>
        </div>
      )}
    </>
  );
}

export function CasePage() {
  const { id } = useParams();
  const { t } = useLang();
  const q = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  return (
    <div className="tw-mx-auto tw-max-w-3xl tw-space-y-3">
      <Link to="/doctor/review" className="tw-text-sm tw-font-semibold tw-text-[#0B8FAC]">← {t('Back')}</Link>
      <Load q={q}>{(all) => { const c = all.find((x) => x.id === id); return c ? <CaseView c={c} /> : <Muted>{t('Not found.')}</Muted>; }}</Load>
    </div>
  );
}
