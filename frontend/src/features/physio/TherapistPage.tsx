import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useState } from 'react';
import type { PatientSummary, PhysioSession } from '../../api';
import { Btn, Card, ErrorNote, Load, Muted, PageName, Tag } from '../../components/ui';
import { physioService } from '../../services/physioService';
import { recordsService } from '../../services/recordsService';
import { useLang } from '../../i18n';
import { PatientLink } from '../records/PatientDrawer';
import { Engines } from './engines';

function useTherapy() {
  const { pick } = useLang();
  const patients = useQuery({ queryKey: ['patient-list'], queryFn: recordsService.patients }).data ?? [];
  const exercises = useQuery({ queryKey: ['exercises'], queryFn: physioService.exercises }).data ?? [];
  const data = useQuery({ queryKey: ['therapist'], queryFn: physioService.therapist });
  return {
    patients, exercises, data,
    patientOf: (id: string) => patients.find((x) => x.id === id),
    exerciseName: (key: string) => { const e = exercises.find((x) => x.key === key); return e ? pick(e.nameEn, e.nameAr) : ''; },
  };
}

/** One session: what the patient reported, and the therapist's review. */
function SessionRow({ s, patient, exercise }: { s: PhysioSession; patient?: PatientSummary; exercise: string }) {
  const { t, dayMonth } = useLang();
  const qc = useQueryClient();
  const [comment, setComment] = useState('');
  const confirm = useMutation({
    mutationFn: () => physioService.confirm(s.id, comment),
    onSuccess: () => void qc.invalidateQueries({ queryKey: ['therapist'] }),
  });
  return (
    <div className="tw-space-y-2 tw-border-t tw-py-3 tw-text-sm">
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2">
        <span>{patient && <PatientLink id={patient.id} nameEn={patient.nameEn} nameAr={patient.nameAr} />} · {exercise}</span>
        {s.confirmedAt ? <span className="tw-text-xs">{t('Confirmed by doctor')}</span> : <Tag c="tw-bg-[#F2A93B]/25">{t('Review Flag')}</Tag>}
      </div>
      <div className="tw-text-xs tw-text-slate-500">{dayMonth(s.completedAt)}{s.setsDone !== undefined && <> · {s.setsDone} {t('sets')} · {s.repsDone} {t('reps')} · {t('Pain: ')}{s.painLevel}/10</>}</div>
      <div className="tw-text-xs tw-text-slate-500">{s.formScore !== undefined ? <>{t('Form score: ')}{s.formScore}%</> : t('No motion data: awaiting integration')}</div>
      {s.confirmedAt ? s.doctorComment && <div className="tw-rounded-xl tw-bg-brand-soft tw-p-2 tw-text-[#444444]">{s.doctorComment}</div> : (
        <div className="tw-flex tw-flex-wrap tw-gap-2">
          <input aria-label={t('Comment for the patient')} placeholder={t('Comment for the patient (optional)')} maxLength={1000} className="tw-min-w-0 tw-flex-1 tw-rounded-xl tw-border tw-p-2 tw-text-sm" value={comment} onChange={(e) => setComment(e.target.value)} />
          <Btn k="o" disabled={confirm.isPending} onClick={() => confirm.mutate()}>{t('Confirm reviewed')}</Btn>
        </div>
      )}
      <ErrorNote error={confirm.error} />
    </div>
  );
}

export function TherapyReviewsPage() {
  const { t } = useLang();
  const { data, patientOf, exerciseName } = useTherapy();
  return (
    <>
      <PageName>{t('Smart Physical Therapy')}</PageName>
    <div className="tw-space-y-4">
      <Card>
        <div className="tw-mb-2 tw-font-medium">{t('Exercise sessions')}</div>
        <Load q={data}>
          {({ sessions }) => sessions.length === 0 ? <Muted>{t('No sessions yet.')}</Muted> : <>{sessions.map((s) => <SessionRow key={s.id} s={s} patient={patientOf(s.patientId)} exercise={exerciseName(s.exerciseKey)} />)}</>}
        </Load>
      </Card>
      <Engines />
    </div>
    </>
  );
}

export function ExercisesPage() {
  const { t, pick } = useLang();
  const { patients, exercises, data, patientOf, exerciseName } = useTherapy();
  const [f, setF] = useState({ patient: '', exercise: '', sets: 3, reps: 10 });
  const patient = f.patient || (patients[0]?.id ?? '');
  const exercise = f.exercise || (exercises[0]?.key ?? '');
  const qc = useQueryClient();
  const add = useMutation({
    mutationFn: () => physioService.prescribe(patient, exercise, f.sets, f.reps),
    onSuccess: () => void qc.invalidateQueries({ queryKey: ['therapist'] }),
  });
  const input = 'tw-rounded-xl tw-border tw-p-2.5 tw-text-sm';
  return (
    <Card cls="tw-mx-auto tw-max-w-xl tw-space-y-3">
      <h1 className="tw-font-medium">{t('Prescribe Smart PT Exercises')}</h1>
      <div className="tw-grid tw-grid-cols-3 tw-gap-2">
        <select aria-label={pick('Patient', 'المريض')} className={`tw-col-span-3 ${input}`} value={patient} onChange={(e) => setF({ ...f, patient: e.target.value })}>{patients.map((p) => <option key={p.id} value={p.id}>{pick(p.nameEn, p.nameAr)}</option>)}</select>
        <select aria-label={t('Exercises')} className={`tw-col-span-3 ${input}`} value={exercise} onChange={(e) => setF({ ...f, exercise: e.target.value })}>{exercises.map((x) => <option key={x.key} value={x.key}>{pick(x.nameEn, x.nameAr)}</option>)}</select>
        <input aria-label={t('sets')} type="number" min={1} max={20} className={input} value={f.sets} onChange={(e) => setF({ ...f, sets: +e.target.value })} />
        <input aria-label={t('reps')} type="number" min={1} max={100} className={input} value={f.reps} onChange={(e) => setF({ ...f, reps: +e.target.value })} />
        <Btn disabled={!patient || !exercise || add.isPending} onClick={() => add.mutate()}>{t('Prescribe')}</Btn>
      </div>
      <ErrorNote error={add.error} />
      <div className="tw-text-xs tw-text-slate-500">{t('Sets · Reps — the patient sees these in Smart Physical Therapy.')}</div>
      <Load q={data}>{({ prescriptions }) => <>{prescriptions.map((e) => { const p = patientOf(e.patientId); return <div key={e.id} className="tw-flex tw-justify-between tw-border-t tw-pt-2 tw-text-sm"><span>{exerciseName(e.exerciseKey)}{p && <> · <PatientLink id={p.id} nameEn={p.nameEn} nameAr={p.nameAr} /></>}</span><span className="tw-text-slate-500">{e.sets} × {e.reps}</span></div>; })}</>}</Load>
    </Card>
  );
}
