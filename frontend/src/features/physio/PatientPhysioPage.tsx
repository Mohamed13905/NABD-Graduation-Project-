import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Camera } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import type { Exercise, ExercisePrescription } from '../../api';
import { Btn, Card, ErrorNote, Load, Muted, Page, Tag, toast } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { physioService } from '../../services/physioService';
import { onNotificationCreated } from '../../services/signalrService';
import { Engines } from './engines';

type CameraState = 'idle' | 'requesting' | 'granted' | 'denied' | 'unavailable';
const CAMERA: Record<CameraState, string> = {
  idle: tk('Not requested'),
  requesting: tk('Waiting for permission…'),
  granted: tk('Allowed'),
  denied: tk('Blocked. Allow the camera in browser settings.'),
  unavailable: tk('No camera available'),
};

/** Drawn example of an arm raise. It does not use the camera. */
function SampleMotion({ angle }: { angle: number }) {
  const r = (angle * Math.PI) / 180;
  return (
    <svg viewBox="0 0 320 240" className="tw-absolute tw-inset-0 tw-h-full tw-w-full" aria-hidden>
      <circle cx="160" cy="52" r="14" fill="none" stroke="rgb(var(--nabd-secondary))" strokeWidth="3" />
      <g stroke="rgb(var(--nabd-secondary))" strokeWidth="4" strokeLinecap="round"><line x1="160" y1="66" x2="160" y2="145" /><line x1="160" y1="145" x2="135" y2="215" /><line x1="160" y1="145" x2="185" y2="215" /><line x1="160" y1="82" x2="132" y2="138" /><line x1="160" y1="82" x2={160 + 58 * Math.sin(r)} y2={82 + 58 * Math.cos(r)} /></g>
    </svg>
  );
}

/** What the patient did, sent to the therapist for review. Camera tracking is not built, so the patient types it in. */
function LogSession({ item }: { item: ExercisePrescription }) {
  const { t } = useLang();
  const qc = useQueryClient();
  const [f, setF] = useState({ sets: item.sets, reps: item.sets * item.reps, pain: 0 });
  const save = useMutation({
    mutationFn: () => physioService.log({ prescriptionId: item.id, setsDone: f.sets, repsDone: f.reps, painLevel: f.pain }),
    onSuccess: () => { toast(t('Session saved for your therapist')); void qc.invalidateQueries({ queryKey: ['my-sessions'] }); },
  });
  const input = 'tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm';
  return (
    <Card cls="tw-space-y-2">
      <div className="tw-font-medium">{t('Log this session')}</div>
      <div className="tw-grid tw-grid-cols-3 tw-gap-2 tw-text-xs tw-text-slate-500">
        <label>{t('Sets done')}<input type="number" min={1} max={50} className={input} value={f.sets} onChange={(e) => setF({ ...f, sets: +e.target.value })} /></label>
        <label>{t('Reps done')}<input type="number" min={0} max={5000} className={input} value={f.reps} onChange={(e) => setF({ ...f, reps: +e.target.value })} /></label>
        <label>{t('Pain (0–10)')}<select className={input} value={f.pain} onChange={(e) => setF({ ...f, pain: +e.target.value })}>{Array.from({ length: 11 }, (_, n) => <option key={n} value={n}>{n}</option>)}</select></label>
      </div>
      <Btn disabled={save.isPending} onClick={() => save.mutate()}>{t('Save session')}</Btn>
      <ErrorNote error={save.error} />
    </Card>
  );
}

/** Past sessions with the therapist's review. */
function History({ exercises }: { exercises: Exercise[] }) {
  const { t, pick, dayMonth } = useLang();
  const q = useQuery({ queryKey: ['my-sessions'], queryFn: physioService.mySessions });
  const nameOf = (key: string) => { const e = exercises.find((x) => x.key === key); return e ? pick(e.nameEn, e.nameAr) : ''; };
  return (
    <Card cls="tw-space-y-2">
      <div className="tw-font-medium">{t('My sessions')}</div>
      <Load q={q}>{(list) => list.length === 0 ? <Muted>{t('No sessions yet.')}</Muted> : <>{list.map((s) => (
        <div key={s.id} className="tw-space-y-1 tw-border-t tw-pt-2 tw-text-sm">
          <div className="tw-flex tw-items-center tw-justify-between tw-gap-2"><span className="tw-font-medium">{nameOf(s.exerciseKey)}</span>{s.confirmedAt ? <Tag c="tw-bg-[#2FB67C]/20">{t('Confirmed by doctor')}</Tag> : <Tag c="tw-bg-[#F2A93B]/25">{t('Awaiting review')}</Tag>}</div>
          <div className="tw-text-xs tw-text-slate-500">{dayMonth(s.completedAt)}{s.setsDone !== undefined && <> · {s.setsDone} {t('sets')} · {s.repsDone} {t('reps')} · {t('Pain: ')}{s.painLevel}/10</>}</div>
          {s.doctorComment && <div className="tw-rounded-xl tw-bg-brand-soft tw-p-2 tw-text-[#444444]">{s.doctorComment}</div>}
        </div>
      ))}</>}</Load>
    </Card>
  );
}

function Session({ items }: { items: ExercisePrescription[] }) {
  const { t, pick } = useLang();
  const exercises = useQuery({ queryKey: ['exercises'], queryFn: physioService.exercises });
  const [selected, setSelected] = useState<string | null>(null);
  const [camera, setCamera] = useState<CameraState>('idle');
  const [stream, setStream] = useState<MediaStream | null>(null);
  const [sample, setSample] = useState(false);
  const [tick, setTick] = useState(0);
  const video = useRef<HTMLVideoElement>(null);
  const run = useRef(0);
  // The picture stays on this screen. Nothing is recorded, sent or analysed.
  useEffect(() => { if (video.current) video.current.srcObject = stream; return () => stream?.getTracks().forEach((x) => x.stop()); }, [stream]);
  useEffect(() => () => { run.current += 1; }, []);
  useEffect(() => { if (!sample) return; const timer = setInterval(() => setTick((n) => n + 1), 250); return () => clearInterval(timer); }, [sample]);
  const nameOf = (key: string) => { const e = exercises.data?.find((x) => x.key === key); return e ? pick(e.nameEn, e.nameAr) : ''; };
  const exerciseOf = (p: ExercisePrescription) => exercises.data?.find((x) => x.key === p.exerciseKey);
  const start = async () => {
    const mine = ++run.current;
    setCamera('requesting');
    try {
      const s = await navigator.mediaDevices.getUserMedia({ video: true });
      if (mine !== run.current) return s.getTracks().forEach((x) => x.stop());
      setStream(s);
      setCamera('granted');
    } catch (e) {
      if (mine === run.current) setCamera((e as Error).name === 'NotAllowedError' ? 'denied' : 'unavailable');
    }
  };
  const end = () => { run.current += 1; setStream(null); setCamera('idle'); setSample(false); setTick(0); };
  const angle = Math.abs(Math.sin(tick / 5)) * 95;
  const cue = angle > 75 ? t('Good form, hold the position') : angle > 45 ? t('Raise your arm to shoulder level') : t('Start by lifting your arm slowly');
  const current = items.find((x) => x.id === selected);
  const guide = sample ? t('Sample: ') + cue : !current ? t('Choose an exercise') : camera === 'granted' ? t('Pending: live tracking is not connected yet') : t('Ready to start');
  return (
    <div className="tw-grid tw-gap-4 md:tw-grid-cols-3">
      <div className="tw-space-y-3">
      <Card cls="tw-space-y-2">
        <div className="tw-font-medium">{t('Prescribed exercises')}</div>
        {!items.length && <Muted>{t('Your therapist has not added exercises yet.')}</Muted>}
        {items.map((e) => <button key={e.id} type="button" aria-pressed={selected === e.id} disabled={camera !== 'idle' || sample} onClick={() => setSelected(e.id)} className={`tw-w-full tw-rounded-xl tw-border tw-p-3 tw-text-start tw-text-sm ${selected === e.id ? 'tw-border-brand tw-bg-brand-soft tw-text-[#444444]' : ''}`}><div className="tw-font-medium">{nameOf(e.exerciseKey)}</div><div className="tw-text-xs tw-text-slate-500">{e.sets} {t('sets')} × {e.reps} {t('reps')}</div></button>)}
      </Card>
      <History exercises={exercises.data ?? []} />
      </div>
      <div className="tw-space-y-3 md:tw-col-span-2">
        <Card cls="tw-space-y-2 tw-text-sm"><div>{t('Camera: ')}{t(CAMERA[camera])}</div><div aria-live="polite">{t('Guidance: ')}{guide}</div>{current && exerciseOf(current) && <div className="tw-text-slate-500">{pick(exerciseOf(current)?.instructionsEn ?? '', exerciseOf(current)?.instructionsAr ?? '')}</div>}<span className="tw-inline-flex tw-rounded-full tw-bg-[#F2A93B]/25 tw-px-3 tw-py-1 tw-text-xs">{t('Review Flag: awaiting integration')}</span></Card>
        <div className="tw-relative tw-aspect-[4/3] tw-overflow-hidden tw-rounded-2xl tw-bg-[#333333]">
          {camera === 'granted' && <video ref={video} autoPlay muted playsInline className="tw-h-full tw-w-full tw-object-cover" />}
          {sample ? <SampleMotion angle={angle} /> : camera !== 'granted' && <div className="tw-flex tw-h-full tw-items-center tw-justify-center tw-text-white/60"><Camera size={40} aria-hidden /></div>}
        </div>
        <div className="tw-flex tw-flex-wrap tw-gap-2">
          {camera === 'idle' ? <Btn disabled={!current} onClick={() => void start()}>{t('Allow camera and start')}</Btn> : <Btn k="d" onClick={end}>{t('End session')}</Btn>}
          <Btn k="o" disabled={!current} onClick={() => setSample(!sample)}>{sample ? t('Hide sample motion') : t('Show sample motion (arm raise)')}</Btn>
        </div>
        {current && <LogSession key={current.id} item={current} />}
        <Engines />
      </div>
    </div>
  );
}

function Exercises() {
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['my-exercises'], queryFn: physioService.myExercises });
  // A new exercise or a therapist's review arrives as a notification.
  useEffect(() => onNotificationCreated(() => {
    void qc.invalidateQueries({ queryKey: ['my-exercises'] });
    void qc.invalidateQueries({ queryKey: ['my-sessions'] });
  }), [qc]);
  return <Load q={q}>{(items) => <Session items={items} />}</Load>;
}

export function PatientPhysioPage() {
  const { t } = useLang();
  const access = useQuery({ queryKey: ['physio-access'], queryFn: physioService.access });
  return (
    <Page name={t('Smart Physical Therapy')}>
      <Load q={access}>{(open) => (open ? <Exercises /> : <Card>{t('Smart Physical Therapy opens after you book a physical therapy doctor.')}</Card>)}</Load>
    </Page>
  );
}
