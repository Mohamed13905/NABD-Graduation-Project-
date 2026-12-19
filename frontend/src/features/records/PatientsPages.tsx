import { useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api, type PatientRecord } from '../../api';
import { Card, Empty, Load, PageTitle } from '../../components/ui';
import { useLang } from '../../i18n';
import { Prescription } from './Prescription';
import { DocumentList } from './RecordsPage';

export function ageOf(dob: string, now = new Date()): number {
  const [y, m, d] = dob.split('-').map(Number);
  const beforeBirthday = now.getMonth() + 1 < m || (now.getMonth() + 1 === m && now.getDate() < d);
  return now.getFullYear() - y - (beforeBirthday ? 1 : 0);
}

export function PatientsPage() {
  const { t, pick } = useLang();
  const [search, setSearch] = useState('');
  const q = useQuery({ queryKey: ['patients'], queryFn: api.patients });
  const s = search.trim().toLowerCase();
  return (
    <>
      <PageTitle lead={t('Patients you treat, or who have a case in your specialty.')}>{t('Patients')}</PageTitle>
      <Card>
        <input type="search" className="form-control mb-3" aria-label={t('Search by name')} placeholder={t('Search by name')} value={search} onChange={(e) => setSearch(e.target.value)} />
        <Load q={q}>
          {(all) => {
            const list = all.filter((p) => `${p.nameEn} ${p.nameAr}`.toLowerCase().includes(s));
            return list.length ? (
              <div className="list-group list-group-flush">{list.map((p) => <Link key={p.id} to={`/doctor/patients/${p.id}`} className="list-group-item list-group-item-action bg-transparent px-0 d-flex justify-content-between"><strong>{pick(p.nameEn, p.nameAr)}</strong><span>{t('Age')}: {ageOf(p.dob)}</span></Link>)}</div>
            ) : <Empty>{t('No patients found.')}</Empty>;
          }}
        </Load>
      </Card>
    </>
  );
}

export function PatientSummary({ p }: { p: PatientRecord }) {
  const { t } = useLang();
  return (
    <div className="d-flex flex-wrap gap-2">
      <span className="badge text-bg-light border">{t('Age')}: {ageOf(p.dob)}</span>
      <span className="badge text-bg-light border">{p.gender === 'f' ? t('Female') : t('Male')}</span>
      {p.bloodType && <span className="badge text-bg-light border">{t('Blood type')}: <span dir="ltr">{p.bloodType}</span></span>}
      {p.allergies.map((a) => <span key={a} className="badge text-bg-danger">{t('Allergy')}: {a}</span>)}
      {p.chronic.map((c) => <span key={c} className="badge text-bg-warning">{t('Chronic')}: {c}</span>)}
      {!p.allergies.length && !p.chronic.length && <span className="small">{t('No recorded allergies or chronic conditions')}</span>}
    </div>
  );
}

export function PatientFilePage() {
  const { id = '' } = useParams();
  const { t, pick } = useLang();
  const patient = useQuery({ queryKey: ['patient', id], queryFn: () => api.patient(id) });
  const visits = useQuery({ queryKey: ['visits', id], queryFn: () => api.visits(id) });
  const docs = useQuery({ queryKey: ['documents', id], queryFn: () => api.documents(id) });
  return (
    <>
      <Link to="/doctor/patients" className="d-inline-block mb-3">{t('Back to the list')}</Link>
      <Load q={patient}>
        {(p) => (
          <div className="d-flex flex-column gap-4">
            <Card>
              <div className="d-flex flex-wrap justify-content-between gap-2 mb-2"><h1 className="h4 mb-0">{pick(p.nameEn, p.nameAr)}</h1><Link className="btn btn-sm btn-primary" to={`/doctor/prescriptions?patient=${p.id}`}>{t('Write a prescription')}</Link></div>
              <PatientSummary p={p} />
            </Card>
            <Card title={t('Past visits')}><Load q={visits}>{(list) => list.length ? <div className="d-flex flex-column gap-3">{list.map((v) => <Prescription key={v.id} visit={v} patientName={pick(p.nameEn, p.nameAr)} />)}</div> : <Empty>{t('Nothing here yet.')}</Empty>}</Load></Card>
            <Card title={t('Labs & radiology')}><Load q={docs}>{(list) => <DocumentList docs={list} />}</Load></Card>
          </div>
        )}
      </Load>
    </>
  );
}
