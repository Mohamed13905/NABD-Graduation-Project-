import { useMutation, useQuery } from '@tanstack/react-query';
import { useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { api, toAttachment, type PatientDocument } from '../../api';
import { useAuth } from '../../app/auth';
import { AttachmentView } from '../../components/Attachment';
import { Card, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { PatientCaseCard } from '../triage/PatientCaseCard';
import { Prescription } from './Prescription';

export function DocumentList({ docs }: { docs: PatientDocument[] }) {
  const { t, date } = useLang();
  if (!docs.length) return <Empty>{t('No uploaded documents')}</Empty>;
  return (
    <ul className="list-group list-group-flush">
      {docs.map((d) => <li key={d.id} className="list-group-item bg-transparent px-0"><AttachmentView a={d.attachment} /><small className="text-body-secondary">{date(d.createdAt)}</small></li>)}
    </ul>
  );
}

function AddDocument() {
  const { t } = useLang();
  const input = useRef<HTMLInputElement>(null);
  const [error, setError] = useState<unknown>(null);
  const add = useMutation({ mutationFn: api.addDocument, onSuccess: () => toast(t('Document added')), onError: setError });
  return (
    <>
      <input
        ref={input} type="file" hidden accept="image/jpeg,image/png,image/webp,application/pdf"
        onChange={(e) => {
          const file = e.target.files?.[0];
          e.target.value = '';
          setError(null);
          if (!file) return;
          try { add.mutate(toAttachment(file)); } catch (err) { setError(err); }
        }}
      />
      <button type="button" className="btn btn-sm btn-outline-primary mb-2" disabled={add.isPending} onClick={() => input.current?.click()}>{t('Upload images or PDFs')}</button>
      <ErrorNote error={error} />
    </>
  );
}

export function RecordsPage() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const visits = useQuery({ queryKey: ['visits', 'mine'], queryFn: () => api.visits() });
  const docs = useQuery({ queryKey: ['documents', 'mine'], queryFn: () => api.documents() });
  const cases = useQuery({ queryKey: ['my-cases'], queryFn: api.myCases });
  const name = user ? pick(user.nameEn, user.nameAr) : '';
  return (
    <div className="container py-4">
      <PageTitle>{t('Records & prescriptions')}</PageTitle>
      <div className="row g-4">
        <div className="col-lg-6">
          <Card title={t('Visits and prescriptions')}>
            <Load q={visits}>
              {(list) => list.length === 0 ? <Empty>{t('No prescriptions yet. They appear here once your doctor sends them.')}</Empty> : (
                <div className="d-flex flex-column gap-3">{list.map((v) => <Prescription key={v.id} visit={v} patientName={name} />)}</div>
              )}
            </Load>
          </Card>
        </div>
        <div className="col-lg-6 d-flex flex-column gap-4">
          <Card title={t('Cases reviewed by doctors')} action={<Link className="btn btn-sm btn-outline-primary" to="/triage">{t('Start AI triage')}</Link>}>
            <Load q={cases}>
              {(list) => list.length === 0 ? <Empty>{t('No cases yet.')}</Empty> : <div className="d-flex flex-column gap-3">{list.map((c) => <PatientCaseCard key={c.id} c={c} />)}</div>}
            </Load>
          </Card>
          <Card title={t('My documents')} action={<Link className="btn btn-sm btn-outline-primary" to="/uploads">{t('Send a study for review')}</Link>}>
            <AddDocument />
            <Load q={docs}>{(list) => <DocumentList docs={list} />}</Load>
          </Card>
        </div>
      </div>
    </div>
  );
}
