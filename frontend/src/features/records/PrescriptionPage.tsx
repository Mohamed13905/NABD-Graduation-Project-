import { useMutation, useQuery } from '@tanstack/react-query';
import { Plus, Trash2 } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { useSearchParams } from 'react-router-dom';
import { api, type Medication, type OrderedTest } from '../../api';
import { Card, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { PatientSummary } from './PatientsPages';

const EMPTY: Medication = { name: '', dosage: '', frequency: '', duration: '', instructions: '' };

function Builder({ patientId, onSent }: { patientId: string; onSent: () => void }) {
  const { t } = useLang();
  const [meds, setMeds] = useState<Medication[]>([EMPTY]);
  const [tests, setTests] = useState<OrderedTest[]>([]);
  const [test, setTest] = useState<OrderedTest>({ name: '', kind: 'lab' });
  const [diagnosis, setDiagnosis] = useState('');
  const [notes, setNotes] = useState('');
  const filled = meds.filter((m) => m.name.trim());
  // A row with details but no drug name must not be dropped silently.
  const nameless = meds.some((m) => !m.name.trim() && Object.values(m).some((v) => v.trim()));
  const incomplete = filled.some((m) => !m.dosage.trim() || !m.frequency.trim());
  const pendingTest = !!test.name.trim();
  const send = useMutation({
    mutationFn: () => api.prescribe({ patientId, diagnosis: diagnosis.trim(), notes: notes.trim(), medications: filled, tests }),
    onSuccess: () => { toast(t('Prescription sent. The patient can see it now.')); onSent(); },
  });
  const set = (i: number, k: keyof Medication, v: string) => setMeds(meds.map((m, j) => (j === i ? { ...m, [k]: v } : m)));
  const labels: [keyof Medication, string, string][] = [['name', t('Medication name'), 'col-md-6'], ['dosage', t('Dosage'), 'col-6 col-md-3'], ['frequency', t('Frequency'), 'col-6 col-md-3'], ['duration', t('Duration'), 'col-6 col-md-4'], ['instructions', t('Instructions'), 'col-6 col-md-8']];
  const addTest = () => { setTests([...tests, { ...test, name: test.name.trim() }]); setTest({ ...test, name: '' }); };
  const submit = (e: FormEvent) => { e.preventDefault(); send.mutate(); };
  return (
    <form onSubmit={submit} className="d-flex flex-column gap-4">
      <Card title={t('Diagnosis')}><input className="form-control" dir="auto" aria-label={t('Diagnosis')} value={diagnosis} onChange={(e) => setDiagnosis(e.target.value)} /></Card>
      <Card title={t('Medications')} action={<button type="button" className="btn btn-sm btn-outline-primary" onClick={() => setMeds([...meds, EMPTY])}><Plus size={15} aria-hidden /> {t('Add medication')}</button>}>
        {meds.map((m, i) => (
          <fieldset key={i} className="border rounded-4 p-3 mb-3">
            <div className="row g-2">
              {labels.map(([k, label, col]) => <div key={k} className={col}><label className="form-label small mb-1" htmlFor={`m${i}${k}`}>{label}</label><input id={`m${i}${k}`} className="form-control" dir="auto" value={m[k]} onChange={(e) => set(i, k, e.target.value)} /></div>)}
            </div>
            {meds.length > 1 && <button type="button" className="btn btn-sm btn-link text-danger px-0 mt-2" onClick={() => setMeds(meds.filter((_, j) => j !== i))}><Trash2 size={15} aria-hidden /> {t('Remove')}</button>}
          </fieldset>
        ))}
      </Card>
      <Card title={t('Requested labs & radiology')}>
        <div className="d-flex flex-wrap gap-2">
          <select className="form-select w-auto" aria-label={t('Test type')} value={test.kind} onChange={(e) => setTest({ ...test, kind: e.target.value as OrderedTest['kind'] })}><option value="lab">{t('Lab test')}</option><option value="radiology">{t('Radiology')}</option></select>
          <input className="form-control flex-grow-1 w-auto" dir="auto" aria-label={t('Test name')} placeholder={t('e.g. CBC, Chest X-Ray')} value={test.name} onChange={(e) => setTest({ ...test, name: e.target.value })} onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); if (pendingTest) addTest(); } }} />
          <button type="button" className="btn btn-outline-primary" disabled={!pendingTest} onClick={addTest}>{t('Add')}</button>
        </div>
        <ul className="list-unstyled mb-0 mt-2">{tests.map((x, i) => <li key={i}>{x.name} ({x.kind === 'lab' ? t('Lab test') : t('Radiology')}) <button type="button" className="btn btn-sm btn-link text-danger" onClick={() => setTests(tests.filter((_, j) => j !== i))}>{t('Remove')}</button></li>)}</ul>
      </Card>
      <Card title={t('Notes for the patient')}><textarea className="form-control" rows={3} dir="auto" aria-label={t('Notes for the patient')} value={notes} onChange={(e) => setNotes(e.target.value)} /></Card>
      {(nameless || incomplete) && <div className="alert alert-warning py-2 mb-0">{t('Every medication needs a name, dosage and frequency.')}</div>}
      {pendingTest && <div className="alert alert-warning py-2 mb-0">{t('Press Add to include the test you typed.')}</div>}
      <ErrorNote error={send.error} />
      <button className="btn btn-primary align-self-start" disabled={!diagnosis.trim() || nameless || incomplete || pendingTest || (!filled.length && !tests.length) || send.isPending}>{t('Send prescription to patient')}</button>
    </form>
  );
}

export function PrescriptionPage() {
  const { t, pick } = useLang();
  const [params, setParams] = useSearchParams();
  const [round, setRound] = useState(0);
  const q = useQuery({ queryKey: ['patients'], queryFn: api.patients });
  const id = params.get('patient') ?? '';
  return (
    <>
      <PageTitle>{t('E-prescription')}</PageTitle>
      <Load q={q}>
        {(list) => {
          const p = list.find((x) => x.id === id);
          return (
            <div className="d-flex flex-column gap-4">
              <Card title={t('Patient')}>
                <select className="form-select mb-2" aria-label={t('Patient')} value={p?.id ?? ''} onChange={(e) => setParams(e.target.value ? { patient: e.target.value } : {})}>
                  <option value="">{t('Select')}</option>{list.map((x) => <option key={x.id} value={x.id}>{pick(x.nameEn, x.nameAr)}</option>)}
                </select>
                {p && <PatientSummary p={p} />}
              </Card>
              {p && <Builder key={`${p.id}-${round}`} patientId={p.id} onSent={() => setRound(round + 1)} />}
            </div>
          );
        }}
      </Load>
    </>
  );
}
