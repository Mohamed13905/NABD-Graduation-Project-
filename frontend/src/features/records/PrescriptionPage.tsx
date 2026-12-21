import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { FlaskConical, ScanLine, X } from 'lucide-react';
import { useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import type { Medication, OrderedTest, PatientSummary } from '../../api';
import { Btn, Card, ErrorNote, Load, Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { recordsService } from '../../services/recordsService';

const EMPTY: Medication = { name: '', dosage: '', frequency: '', duration: '', instructions: '' };
const QUICK: OrderedTest[] = [{ name: 'CBC', kind: 'lab' }, { name: 'HbA1c', kind: 'lab' }, { name: 'Lipid panel', kind: 'lab' }, { name: 'Chest X-Ray', kind: 'radiology' }, { name: 'Knee MRI', kind: 'radiology' }];

function Builder({ list, p, choose }: { list: PatientSummary[]; p: PatientSummary; choose: (id: string) => void }) {
  const { t, pick } = useLang();
  const [notes, setNotes] = useState('');
  const [meds, setMeds] = useState<Medication[]>([EMPTY]);
  const [tests, setTests] = useState<OrderedTest[]>([]);
  const [test, setTest] = useState<OrderedTest>({ name: '', kind: 'lab' });
  const [sentTo, setSentTo] = useState('');
  const filled = meds.filter((m) => m.name.trim());
  // A row with details but no drug name must not be dropped silently.
  const incomplete = meds.some((m) => (m.name.trim() ? !m.dosage.trim() || !m.frequency.trim() : Object.values(m).some((v) => v.trim())));
  const withTest = (x: OrderedTest, all = tests) => (!x.name.trim() || all.some((y) => y.name === x.name.trim()) ? all : [...all, { ...x, name: x.name.trim() }]);
  const wanted = withTest(test);
  const name = pick(p.nameEn, p.nameAr);
  const qc = useQueryClient();
  const send = useMutation({
    mutationFn: () => recordsService.prescribe({ patientId: p.id, diagnosis: notes.trim() || '—', notes: notes.trim(), medications: filled, tests: wanted }),
    onSuccess: () => { void qc.invalidateQueries({ queryKey: ['visits', p.id] }); setNotes(''); setMeds([EMPTY]); setTests([]); setTest({ ...test, name: '' }); setSentTo(name); },
  });
  const set = (i: number, k: keyof Medication, v: string) => { setSentTo(''); setMeds(meds.map((m, j) => (j === i ? { ...m, [k]: v } : m))); };
  const fields: [keyof Medication, string][] = [['name', t('Medication Name')], ['dosage', t('Dosage')], ['frequency', t('Frequency')], ['duration', t('Duration')], ['instructions', t('Instructions')]];
  const notesLabel = t('Clinical notes / diagnosis / patient instructions');
  const add = () => { setTests(wanted); setTest({ ...test, name: '' }); };
  return (
    <Card cls="tw-space-y-3">
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2"><h1 className="tw-font-medium">{t('E-Prescription Builder')}</h1><span className="tw-rounded-full tw-bg-[#D2EBE7] tw-px-3 tw-py-1 tw-text-xs tw-text-[#075f73]">{t('Selected patient: ')}{name}</span></div>
      <select aria-label={pick('Patient', 'المريض')} value={p.id} onChange={(e) => choose(e.target.value)} className="tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm">{list.map((x) => <option key={x.id} value={x.id}>{pick(x.nameEn, x.nameAr)}</option>)}</select>
      <textarea value={notes} onChange={(e) => setNotes(e.target.value)} rows={3} dir="auto" aria-label={notesLabel} placeholder={notesLabel} className="tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm" />
      {meds.map((m, i) => (
        <div key={i} className="tw-grid tw-grid-cols-2 tw-gap-2 tw-rounded-xl tw-bg-[#D2EBE7] tw-p-2 md:tw-grid-cols-6">
          {fields.map(([k, label]) => <input key={k} value={m[k]} onChange={(e) => set(i, k, e.target.value)} aria-label={label} placeholder={label} className="tw-rounded-lg tw-border tw-p-2 tw-text-xs" />)}
          <Btn k="d" cls="!tw-py-1 tw-text-xs" disabled={meds.length === 1} onClick={() => setMeds(meds.filter((_, j) => j !== i))}>{t('Remove')}</Btn>
        </div>
      ))}
      <Btn k="o" onClick={() => setMeds([...meds, EMPTY])}>+ {t('Add medication')}</Btn>
      <div className="tw-space-y-3 tw-rounded-2xl tw-border-2 tw-border-dashed tw-p-3">
        <div className="tw-flex tw-items-center tw-gap-2 tw-text-sm tw-font-medium"><span className="tw-text-[#0B8FAC]"><FlaskConical size={18} aria-hidden /></span>{t('Requested Labs & Radiology')}</div>
        <div className="tw-flex tw-flex-wrap tw-gap-2">
          <select aria-label={t('Test type')} value={test.kind} onChange={(e) => setTest({ ...test, kind: e.target.value as OrderedTest['kind'] })} className="tw-rounded-xl tw-border tw-p-2 tw-text-sm"><option value="lab">{t('Lab test')}</option><option value="radiology">{t('Radiology')}</option></select>
          <input value={test.name} onChange={(e) => setTest({ ...test, name: e.target.value })} onKeyDown={(e) => e.key === 'Enter' && add()} aria-label={t('Test name')} placeholder={t('e.g. CBC, Chest X-Ray')} className="tw-min-w-0 tw-flex-1 tw-rounded-xl tw-border tw-p-2 tw-text-sm" />
          <Btn cls="!tw-py-2" onClick={add}>+ {t('Add')}</Btn>
        </div>
        <div className="tw-flex tw-flex-wrap tw-gap-1.5">{QUICK.map((x) => <button key={x.name} type="button" onClick={() => setTests(withTest(x))} className="tw-rounded-full tw-border tw-border-[#0B8FAC] tw-px-2.5 tw-py-0.5 tw-text-xs tw-text-[#0B8FAC]">+ {x.name}</button>)}</div>
        {tests.length > 0 && <div className="tw-flex tw-flex-wrap tw-gap-2">{tests.map((x) => <span key={x.name} className="tw-flex tw-items-center tw-gap-2 tw-rounded-full tw-bg-[#D2EBE7] tw-px-3 tw-py-1 tw-text-xs tw-text-[#444444]">{x.kind === 'lab' ? <FlaskConical size={13} aria-hidden /> : <ScanLine size={13} aria-hidden />}{x.name}<button type="button" aria-label={`${t('Remove')}: ${x.name}`} onClick={() => setTests(tests.filter((y) => y !== x))}><X size={13} /></button></span>)}</div>}
      </div>
      {incomplete && <div className="tw-text-xs tw-text-[#E0575B]">{t('Every medication needs a name, dosage and frequency.')}</div>}
      <ErrorNote error={send.error} />
      <Btn k="g" disabled={incomplete || (!filled.length && !wanted.length) || send.isPending} onClick={() => send.mutate()}>{t('Send Prescription to Patient')}</Btn>
      {sentTo && <div role="status" className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-2 tw-text-sm">{t('Prescription sent to ')}{sentTo}. {t('It now appears in the patient portal Medical History.')}</div>}
    </Card>
  );
}

export function PrescriptionPage() {
  const { t } = useLang();
  const [params, setParams] = useSearchParams();
  const q = useQuery({ queryKey: ['patient-list'], queryFn: recordsService.patients });
  return (
    <Load q={q}>
      {(list) => {
        const p = list.find((x) => x.id === params.get('patient')) ?? list[0];
        // The key clears the form when the patient changes, so nothing goes to the wrong person.
        return p ? <Builder key={p.id} list={list} p={p} choose={(patient) => setParams({ patient }, { replace: true })} /> : <Card><Muted>{t('No patients found.')}</Muted></Card>;
      }}
    </Load>
  );
}
