import { useMutation, useQuery } from '@tanstack/react-query';
import { Camera, CameraOff, Minus, Plus } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { api, type Exercise, type ExercisePrescription } from '../../api';
import { Card, Empty, ErrorNote, Load, Loading, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';

/** Shows the camera to the patient only. Nothing is recorded, sent or analysed. */
function SelfView() {
  const { t } = useLang();
  const video = useRef<HTMLVideoElement>(null);
  const alive = useRef(true);
  const [stream, setStream] = useState<MediaStream | null>(null);
  const [error, setError] = useState('');
  useEffect(() => { if (video.current) video.current.srcObject = stream; return () => stream?.getTracks().forEach((x) => x.stop()); }, [stream]);
  useEffect(() => { alive.current = true; return () => { alive.current = false; }; }, []);
  const open = async () => {
    setError('');
    try {
      const s = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'user' } });
      if (alive.current) setStream(s); else s.getTracks().forEach((x) => x.stop());
    } catch {
      setError(t('Camera unavailable. Allow access and try again.'));
    }
  };
  return (
    <Card title={t('Camera mirror')} action={<span className="badge text-bg-secondary rounded-pill">{t('AI tracking not connected')}</span>}>
      {stream ? <video ref={video} autoPlay playsInline muted className="w-100 rounded-3" style={{ transform: 'scaleX(-1)' }} /> : <p>{t('Use your camera to watch your own form. Nothing is recorded or sent, and movements are not analysed.')}</p>}
      {error && <div className="alert alert-danger py-2">{error}</div>}
      {stream
        ? <button type="button" className="btn btn-outline-secondary mt-2" onClick={() => setStream(null)}><CameraOff size={18} aria-hidden /> {t('Turn camera off')}</button>
        : <button type="button" className="btn btn-outline-primary" onClick={() => void open()}><Camera size={18} aria-hidden /> {t('Turn camera on')}</button>}
    </Card>
  );
}

function ExerciseLog({ p, exercise }: { p: ExercisePrescription; exercise?: Exercise }) {
  const { t, pick } = useLang();
  const [sets, setSets] = useState(0);
  const [pain, setPain] = useState(0);
  const log = useMutation({ mutationFn: () => api.logSession(p.exerciseKey, sets, pain), onSuccess: () => { setSets(0); setPain(0); toast(t('Session saved. Your therapist will review it.')); } });
  return (
    <li className="list-group-item bg-transparent px-0 py-3">
      <strong>{exercise && pick(exercise.nameEn, exercise.nameAr)}</strong>
      <div className="small text-body-secondary">{t('{{sets}} sets of {{reps}}', { sets: p.sets, reps: p.reps })}</div>
      <div className="d-flex flex-wrap align-items-center gap-3 mt-2">
        <div className="d-flex align-items-center gap-2">
          <span className="small">{t('Sets done')}</span>
          <button type="button" className="btn btn-sm btn-outline-secondary" aria-label={t('One set less')} disabled={sets === 0} onClick={() => setSets(sets - 1)}><Minus size={14} /></button>
          <strong aria-live="polite">{sets}</strong>
          <button type="button" className="btn btn-sm btn-outline-secondary" aria-label={t('One set more')} disabled={sets >= p.sets} onClick={() => setSets(sets + 1)}><Plus size={14} /></button>
        </div>
        <label className="d-flex align-items-center gap-2 small flex-grow-1">{t('Pain (0 to 10)')}<input type="range" min={0} max={10} className="form-range" value={pain} onChange={(e) => setPain(+e.target.value)} /><strong>{pain}</strong></label>
        <button type="button" className="btn btn-sm btn-primary" disabled={sets === 0 || log.isPending} onClick={() => log.mutate()}>{t('Save session')}</button>
      </div>
      {pain >= 7 && <div className="alert alert-warning py-2 mt-2 mb-0">{t('Stop if the pain is strong, and contact your therapist.')}</div>}
      <ErrorNote error={log.error} />
    </li>
  );
}

function PhysioContent() {
  const { t, pick, date } = useLang();
  const list = useQuery({ queryKey: ['my-exercises'], queryFn: api.myExercises });
  const exercises = useQuery({ queryKey: ['exercises'], queryFn: api.exercises });
  const sessions = useQuery({ queryKey: ['my-sessions'], queryFn: api.mySessions });
  const nameOf = (key: string) => { const e = exercises.data?.find((x) => x.key === key); return e ? pick(e.nameEn, e.nameAr) : ''; };
  return (
    <div className="row g-4">
      <div className="col-lg-7">
        <Card title={t('My exercises')}>
          <Load q={list}>
            {(items) => items.length ? <ul className="list-group list-group-flush">{items.map((p) => <ExerciseLog key={p.id} p={p} exercise={exercises.data?.find((x) => x.key === p.exerciseKey)} />)}</ul> : <Empty>{t('Your therapist has not added exercises yet.')}</Empty>}
          </Load>
        </Card>
      </div>
      <div className="col-lg-5 d-flex flex-column gap-4">
        <SelfView />
        <Card title={t('My sessions')}>
          <Load q={sessions}>
            {(items) => items.length ? (
              <ul className="list-group list-group-flush">
                {items.map((s) => (
                  <li key={s.id} className="list-group-item bg-transparent px-0 d-flex justify-content-between gap-2">
                    <span>{nameOf(s.exerciseKey)}<small className="d-block text-body-secondary">{date(s.completedAt)} · {t('Sets')}: {s.setsDone} · {t('Pain')}: {s.painLevel}/10</small></span>
                    <span className={`badge rounded-pill align-self-center ${s.confirmedAt ? 'text-bg-success' : 'text-bg-warning'}`}>{s.confirmedAt ? t('Confirmed by therapist') : t('Awaiting review')}</span>
                  </li>
                ))}
              </ul>
            ) : <Empty>{t('No sessions yet.')}</Empty>}
          </Load>
        </Card>
      </div>
    </div>
  );
}

export function PatientPhysioPage() {
  const { t } = useLang();
  const access = useQuery({ queryKey: ['physio-access'], queryFn: api.hasPhysioAccess });
  if (access.isPending) return <Loading />;
  return (
    <div className="container py-4">
      <PageTitle>{t('Physical therapy')}</PageTitle>
      {access.data ? <PhysioContent /> : (
        <Card><p>{t('This section opens after you book a physical therapy appointment.')}</p><Link className="btn btn-primary" to="/book?specialty=physical_therapy">{t('Book an appointment')}</Link></Card>
      )}
    </div>
  );
}
