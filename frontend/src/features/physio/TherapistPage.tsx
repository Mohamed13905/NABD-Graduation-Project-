import { useMutation, useQuery } from '@tanstack/react-query';
import { useState, type FormEvent } from 'react';
import { api } from '../../api';
import { Card, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';

export function TherapistPage() {
  const { t, pick, date } = useLang();
  const patients = useQuery({ queryKey: ['patients'], queryFn: api.patients });
  const exercises = useQuery({ queryKey: ['exercises'], queryFn: api.exercises });
  const data = useQuery({ queryKey: ['therapist'], queryFn: api.therapistData });
  const [f, setF] = useState({ patient: '', exercise: '', sets: 3, reps: 10 });
  const add = useMutation({ mutationFn: () => api.prescribeExercise(f.patient, f.exercise, f.sets, f.reps), onSuccess: () => { toast(t('Exercise added')); setF({ ...f, exercise: '' }); } });
  const confirm = useMutation({ mutationFn: api.confirmSession });
  const patientName = (id: string) => { const p = patients.data?.find((x) => x.id === id); return p ? pick(p.nameEn, p.nameAr) : ''; };
  const exerciseName = (key: string) => { const e = exercises.data?.find((x) => x.key === key); return e ? pick(e.nameEn, e.nameAr) : ''; };
  const submit = (e: FormEvent) => { e.preventDefault(); add.mutate(); };
  return (
    <>
      <PageTitle>{t('Exercises')}</PageTitle>
      <div className="d-flex flex-column gap-4">
        <Card title={t('Prescribe an exercise')}>
          <form onSubmit={submit}>
            <div className="row g-3">
              <div className="col-md-4"><label className="form-label" htmlFor="x-p">{t('Patient')}</label><select id="x-p" className="form-select" value={f.patient} onChange={(e) => setF({ ...f, patient: e.target.value })}><option value="">{t('Select')}</option>{patients.data?.map((p) => <option key={p.id} value={p.id}>{pick(p.nameEn, p.nameAr)}</option>)}</select></div>
              <div className="col-md-4"><label className="form-label" htmlFor="x-e">{t('Exercise')}</label><select id="x-e" className="form-select" value={f.exercise} onChange={(e) => setF({ ...f, exercise: e.target.value })}><option value="">{t('Select')}</option>{exercises.data?.map((x) => <option key={x.key} value={x.key}>{pick(x.nameEn, x.nameAr)}</option>)}</select></div>
              <div className="col-6 col-md-2"><label className="form-label" htmlFor="x-s">{t('Sets')}</label><input id="x-s" type="number" min={1} max={20} className="form-control" value={f.sets} onChange={(e) => setF({ ...f, sets: +e.target.value })} /></div>
              <div className="col-6 col-md-2"><label className="form-label" htmlFor="x-r">{t('Reps')}</label><input id="x-r" type="number" min={1} max={100} className="form-control" value={f.reps} onChange={(e) => setF({ ...f, reps: +e.target.value })} /></div>
            </div>
            <div className="mt-2"><ErrorNote error={add.error} /></div>
            <button className="btn btn-primary mt-3" disabled={!f.patient || !f.exercise || add.isPending}>{t('Prescribe')}</button>
          </form>
        </Card>
        <Load q={data}>
          {({ prescriptions, sessions }) => (
            <>
              <Card title={t('Patient sessions')}>
                <ErrorNote error={confirm.error} />
                {sessions.length ? (
                  <ul className="list-group list-group-flush">
                    {sessions.map((s) => (
                      <li key={s.id} className="list-group-item bg-transparent px-0 d-flex flex-wrap align-items-center justify-content-between gap-2">
                        <span><strong>{patientName(s.patientId)}</strong> · {exerciseName(s.exerciseKey)}<small className="d-block text-body-secondary">{date(s.completedAt)} · {t('Sets')}: {s.setsDone} · {t('Pain')}: {s.painLevel}/10</small></span>
                        {s.confirmedAt ? <span className="badge text-bg-success rounded-pill">{t('Reviewed')}</span> : <button type="button" className="btn btn-sm btn-outline-success" disabled={confirm.isPending} onClick={() => confirm.mutate(s.id)}>{t('Confirm reviewed')}</button>}
                      </li>
                    ))}
                  </ul>
                ) : <Empty>{t('No sessions yet.')}</Empty>}
                <p className="small text-body-secondary mb-0 mt-2">{t('Patients enter these results themselves. Movement tracking is not connected.')}</p>
              </Card>
              <Card title={t('Prescribed exercises')}>{prescriptions.length ? <ul className="mb-0">{prescriptions.map((e) => <li key={e.id}>{patientName(e.patientId)}: {exerciseName(e.exerciseKey)}, {t('{{sets}} sets of {{reps}}', { sets: e.sets, reps: e.reps })}</li>)}</ul> : <Empty>{t('Nothing here yet.')}</Empty>}</Card>
            </>
          )}
        </Load>
      </div>
    </>
  );
}
