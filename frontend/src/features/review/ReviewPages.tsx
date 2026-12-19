import { useMutation, useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api, type ReviewCase } from '../../api';
import type { CaseAction } from '../../api/mock/caseMachine';
import { useAuth } from '../../app/auth';
import { AttachmentView } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { Card, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { StateBadge, UrgencyBadge } from './caseLabels';

export const isOpen = (c: ReviewCase) => c.state === 'PendingReview' || c.state === 'InReview';

export function CaseList({ cases }: { cases: ReviewCase[] }) {
  const { t, pick, date, time } = useLang();
  if (!cases.length) return <Empty>{t('Nothing to review.')}</Empty>;
  return (
    <div className="list-group list-group-flush">
      {cases.map((c) => (
        <Link key={c.id} to={`/doctor/review/${c.id}`} className="list-group-item list-group-item-action bg-transparent px-0 d-flex flex-wrap align-items-center gap-2">
          <span className="flex-grow-1"><strong>{pick(c.patientNameEn, c.patientNameAr)}</strong><small className="d-block text-body-secondary">{c.kind === 'Upload' ? t('Uploaded study') : t('Triage case')} · {date(c.createdAt)} · {time(c.createdAt)}</small></span>
          <UrgencyBadge urgency={c.urgency} /><StateBadge state={c.state} />
        </Link>
      ))}
    </div>
  );
}

export function ReviewPage() {
  const { t } = useLang();
  const q = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  return (
    <>
      <PageTitle lead={t('Only cases in your specialty. Emergencies first, then the oldest.')}>{t('Case review')}</PageTitle>
      <Load q={q}>
        {(all) => (
          <div className="d-flex flex-column gap-4">
            <Card title={t('Waiting')}><CaseList cases={all.filter(isOpen)} /></Card>
            <Card title={t('Finished')}><CaseList cases={all.filter((c) => !isOpen(c))} /></Card>
          </div>
        )}
      </Load>
    </>
  );
}

const DONE: Record<CaseAction, string> = {
  claim: tk('You are reviewing this case'),
  approve: tk('Released to the patient'),
  'release-edited': tk('Released to the patient'),
  'request-appointment': tk('Visit request sent to the patient'),
  reject: tk('Case closed. The patient sees a neutral message.'),
};

function Actions({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const [mode, setMode] = useState<'edit' | 'reject' | null>(null);
  const [text, setText] = useState('');
  const act = useMutation({
    mutationFn: (v: { action: CaseAction; text?: string }) => api.caseAction(c.id, v.action, c.rowVersion, v.text),
    onSuccess: (_, v) => { setMode(null); toast(t(DONE[v.action])); },
  });
  const open = (m: 'edit' | 'reject') => { setText(m === 'edit' ? c.draft : ''); setMode(m); };

  if (c.state === 'PendingReview') {
    return <><button type="button" className="btn btn-primary" disabled={act.isPending} onClick={() => act.mutate({ action: 'claim' })}>{t('Start review')}</button><ErrorNote error={act.error} /></>;
  }
  if (c.state !== 'InReview') {
    return (
      <>
        {c.releasedText && <><strong>{t('What the patient sees')}</strong><p className="nabd-tint rounded-3 p-3 prewrap mb-0" dir="auto">{c.releasedText}</p></>}
        {c.rejectReason && <><strong>{t('Internal reason (the patient does not see it)')}</strong><p className="mb-0 prewrap" dir="auto">{c.rejectReason}</p></>}
        {c.state === 'AppointmentRequested' && <p className="mb-0">{t('The patient was asked to book a visit.')}</p>}
      </>
    );
  }
  if (c.claimedBy !== user?.doctorId) return <p className="mb-0">{t('This case is being reviewed by {{name}}.', { name: names.doctor(c.claimedBy ?? '') })}</p>;
  return (
    <>
      {mode ? (
        <>
          <label className="form-label" htmlFor="act-text">{mode === 'edit' ? t('Text the patient will receive') : t('Internal reason (the patient does not see it)')}</label>
          <textarea id="act-text" className="form-control" rows={6} dir="auto" value={text} onChange={(e) => setText(e.target.value)} />
          <div className="d-flex flex-wrap gap-2 mt-3">
            <button type="button" className={`btn ${mode === 'edit' ? 'btn-success' : 'btn-danger'}`} disabled={!text.trim() || act.isPending} onClick={() => act.mutate({ action: mode === 'edit' ? 'release-edited' : 'reject', text })}>{mode === 'edit' ? t('Release to patient') : t('Reject case')}</button>
            <button type="button" className="btn btn-outline-secondary" onClick={() => setMode(null)}>{t('Go back')}</button>
          </div>
        </>
      ) : (
        <div className="d-flex flex-wrap gap-2">
          <button type="button" className="btn btn-success" disabled={!c.draft || act.isPending} onClick={() => act.mutate({ action: 'approve' })}>{t('Approve and release')}</button>
          <button type="button" className="btn btn-outline-primary" onClick={() => open('edit')}>{c.draft ? t('Edit') : t('Write a reply')}</button>
          <button type="button" className="btn btn-outline-primary" disabled={act.isPending} onClick={() => act.mutate({ action: 'request-appointment' })}>{t('Request a visit')}</button>
          <button type="button" className="btn btn-outline-danger" onClick={() => open('reject')}>{t('Reject')}</button>
        </div>
      )}
      <div className="mt-2"><ErrorNote error={act.error} /></div>
    </>
  );
}

function CaseView({ c }: { c: ReviewCase }) {
  const { t, pick, date, time } = useLang();
  return (
    <div className="d-flex flex-column gap-4">
      <Card>
        <div className="d-flex flex-wrap justify-content-between gap-2">
          <div><h1 className="h4 mb-1">{pick(c.patientNameEn, c.patientNameAr)}</h1><div className="text-body-secondary">{date(c.createdAt)} · {time(c.createdAt)}</div><Link to={`/doctor/patients/${c.patientId}`}>{t('Open record')}</Link></div>
          <div className="d-flex gap-2 align-items-start"><UrgencyBadge urgency={c.urgency} /><StateBadge state={c.state} /></div>
        </div>
      </Card>
      <Card title={t('Summary')}><p className="prewrap mb-0" dir="auto">{c.summary}</p></Card>
      {c.kind === 'Triage' && (
        <Card title={t('AI draft')}>
          <p className="prewrap" dir="auto">{c.draft || t('No draft was written for this case.')}</p>
          <strong className="small">{t('Sources')}</strong>
          {c.sources.length ? <ul className="small mb-0">{c.sources.map((s, i) => <li key={i}><strong dir="auto">{s.fileName}</strong>: <span dir="auto">{s.excerpt}</span></li>)}</ul> : <p className="small text-body-secondary mb-0">{t('No approved documents support this draft.')}</p>}
        </Card>
      )}
      {c.attachments.length > 0 && <Card title={t('Attachments')}><div className="d-flex flex-column gap-3">{c.attachments.map((a) => <AttachmentView key={a.id} a={a} />)}</div></Card>}
      {c.messages.length > 0 && (
        <Card title={t('Conversation')}>
          <div className="d-flex flex-column gap-2">{c.messages.map((m) => <div key={m.id} className={`bubble ${m.role === 'patient' ? 'mine' : ''} ${m.kind === 'emergency' ? 'danger' : ''}`}>{m.attachment && <AttachmentView a={m.attachment} />}<span className="prewrap" dir="auto">{m.text}</span></div>)}</div>
        </Card>
      )}
      <Card title={t('Decision')}><Actions c={c} /></Card>
    </div>
  );
}

export function CasePage() {
  const { id } = useParams();
  const { t } = useLang();
  const q = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  return (
    <>
      <Link to="/doctor/review" className="d-inline-block mb-3">{t('Back to the list')}</Link>
      <Load q={q}>{(all) => { const c = all.find((x) => x.id === id); return c ? <CaseView c={c} /> : <Empty>{t('Not found.')}</Empty>; }}</Load>
    </>
  );
}
