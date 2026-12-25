import { useQuery } from '@tanstack/react-query';
import { CheckCircle2, ClipboardList, Pause, Play, Plus, RotateCcw } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { AiBadge } from '../../components/AiBadge';
import { gradient } from '../../components/demoContent';
import { clock } from '../../components/duration';
import { TileSection } from '../../components/Tile';
import { Btn, btn, Card, HOVER, Tag } from '../../components/ui';
import { useLang } from '../../i18n';
import { physioService } from '../../services/physioService';
import type { PoseUpdate } from '../../services/poseTrackingService';
import { CameraStage } from './CameraStage';
import { AREAS, LIBRARY, type Area, type LibraryExercise } from './library';

const AREA_KEYS = Object.keys(AREAS) as Area[];

function useDose() {
  const { t } = useLang();
  return (e: LibraryExercise) => `${e.sets} ${t('sets')} × ${e.reps} ${t('reps')}${e.holdSec ? ` · ${t('hold {{n}} s', { n: e.holdSec })}` : ''}`;
}

const START = { running: false, elapsed: 0, sets: 0, reps: 0 };

/** Timer and counters for one exercise. Starts again when another exercise is chosen. */
function useSession(e: LibraryExercise | null) {
  const [s, setS] = useState(START);
  const { running } = s;
  useEffect(() => {
    if (!running) return;
    const timer = setInterval(() => setS((x) => ({ ...x, elapsed: x.elapsed + 1 })), 1000);
    return () => clearInterval(timer);
  }, [running]);
  const count = (reps: number) => setS((x) => {
    if (!e || x.sets >= e.sets) return x;
    if (reps < e.reps) return { ...x, reps };
    const sets = x.sets + 1;
    return { ...x, sets, reps: 0, running: x.running && sets < e.sets };
  });
  return {
    ...s, done: !!e && s.sets >= e.sets,
    addRep: () => count(s.reps + 1),
    countTo: count,
    toggle: () => setS((x) => ({ ...x, running: !x.running })),
    reset: () => setS(START),
  };
}

const Figure = ({ label, value, live }: { label: string; value: string; live?: boolean }) => (
  <div className="tw-rounded-2xl tw-bg-brand-soft tw-p-3 tw-text-center tw-text-[#444444]"><div className="tw-text-xs">{label}</div><div className="tw-text-2xl tw-font-medium tw-tabular-nums" dir="ltr" role={live ? 'timer' : undefined}>{value}</div></div>
);

function Panel({ e, session, tip }: { e: LibraryExercise | null; session: ReturnType<typeof useSession>; tip: string }) {
  const { t, pick, lang } = useLang();
  const dose = useDose();
  if (!e) {
    return (
      <Card cls="tw-flex tw-flex-col tw-items-center tw-justify-center tw-gap-3 tw-p-8 tw-text-center">
        <span className="tw-text-brand"><ClipboardList size={44} strokeWidth={1.5} aria-hidden /></span>
        <div className="tw-font-medium">{t('Choose an exercise')}</div>
        <p className="tw-text-sm tw-text-slate-500">{t('Pick one from the list below. It opens here with its timer and counter.')}</p>
      </Card>
    );
  }
  return (
    <Card cls="tw-space-y-4 tw-p-6">
      <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2"><h2 className="tw-text-xl tw-font-medium">{pick(e.nameEn, e.nameAr)}</h2><Tag c="tw-bg-brand-soft tw-text-[#444444]">{t(AREAS[e.area][0])}</Tag></div>
      <div className="tw-text-sm tw-text-slate-500">{dose(e)}</div>
      <ul className="tw-space-y-1 tw-text-sm">{(lang === 'ar' ? e.cuesAr : e.cuesEn).map((c) => <li key={c} className="tw-flex tw-items-start tw-gap-2"><CheckCircle2 size={16} className="tw-mt-0.5 tw-text-brand" aria-hidden />{c}</li>)}</ul>
      {tip && <div aria-live="polite" className="tw-rounded-xl tw-bg-[#F2A93B]/25 tw-p-3 tw-text-sm">{tip}</div>}
      <div className="tw-grid tw-grid-cols-3 tw-gap-2">
        <Figure label={t('Time')} value={clock(session.elapsed)} live />
        <Figure label={t('Reps done')} value={`${session.done ? e.reps : session.reps} / ${e.reps}`} />
        <Figure label={t('Sets done')} value={`${session.sets} / ${e.sets}`} />
      </div>
      {session.done && <div role="status" className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-3 tw-text-sm">{t('Well done. You finished this exercise.')}</div>}
      <div className="tw-flex tw-flex-wrap tw-gap-2">
        <Btn disabled={session.done} onClick={session.toggle}>{session.running ? <><Pause size={16} aria-hidden />{t('Pause')}</> : <><Play size={16} aria-hidden />{session.elapsed ? t('Resume') : t('Start')}</>}</Btn>
        <Btn k="ob" disabled={!session.running} onClick={session.addRep}><Plus size={16} aria-hidden />{t('Count a rep')}</Btn>
        <Btn k="o" onClick={session.reset}><RotateCcw size={16} aria-hidden />{t('Reset')}</Btn>
      </div>
    </Card>
  );
}

function ExerciseCard({ e, tone, chosen, onChoose }: { e: LibraryExercise; tone: number; chosen: boolean; onChoose: () => void }) {
  const { t, pick, lang } = useLang();
  const dose = useDose();
  const [area, Icon] = AREAS[e.area];
  return (
    <button type="button" aria-pressed={chosen} onClick={onChoose} className={`tw-flex tw-flex-col tw-overflow-hidden tw-rounded-3xl tw-border-2 tw-bg-white tw-text-start tw-shadow-sm active:tw-scale-[0.98] ${HOVER} ${chosen ? 'tw-border-brand' : 'tw-border-transparent'}`}>
      <span className={`tw-flex tw-w-full tw-items-center tw-justify-center tw-bg-gradient-to-br tw-py-7 tw-text-white ${gradient(tone)}`}><Icon size={52} strokeWidth={1.4} aria-hidden /></span>
      <span className="tw-flex tw-flex-1 tw-flex-col tw-gap-2 tw-p-5">
        <span className="tw-flex tw-items-center tw-justify-between tw-gap-2"><span className="tw-text-lg tw-font-medium tw-text-[#444444]">{pick(e.nameEn, e.nameAr)}</span><Tag c="tw-shrink-0 tw-bg-brand-soft tw-text-[#444444]">{t(area)}</Tag></span>
        <span className="tw-text-sm tw-font-medium tw-text-brand">{dose(e)}</span>
        {(lang === 'ar' ? e.cuesAr : e.cuesEn).map((c) => <span key={c} className="tw-text-sm tw-leading-6 tw-text-slate-500">• {c}</span>)}
      </span>
    </button>
  );
}

/** Exercises set by the patient's own therapist. They need a physical therapy booking, which the server checks. */
function Prescribed() {
  const { t } = useLang();
  const access = useQuery({ queryKey: ['physio-access'], queryFn: physioService.access });
  if (!access.data) return null;
  return (
    <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3 tw-rounded-2xl tw-bg-brand-soft tw-p-5 tw-text-[#444444]">
      <div><div className="tw-font-medium">{t('Prescribed exercises')}</div><div className="tw-text-sm">{t('Your therapist’s plan and your saved sessions are in Smart Physical Therapy.')}</div></div>
      <Link className={btn()} to="/physio">{t('Open my plan')}</Link>
    </div>
  );
}

/** Camera and exercise workspace. Not a chat, and open to every patient: nothing here is saved or sent. */
export function ExercisesPage() {
  const { t, pick } = useLang();
  const [area, setArea] = useState<Area | null>(null);
  const [key, setKey] = useState<string | null>(null);
  const [cue, setCue] = useState<PoseUpdate['cue']>();
  const top = useRef<HTMLDivElement>(null);
  const exercise = LIBRARY.find((e) => e.key === key) ?? null;
  const session = useSession(exercise);
  const choose = (next: string) => {
    if (next !== key) { setKey(next); setCue(undefined); session.reset(); }
    void top.current?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };
  const onUpdate = (u: PoseUpdate) => {
    if (u.cue) setCue(u.cue);
    if (u.reps !== undefined) session.countTo(u.reps);
  };
  const chip = (on: boolean) => `tw-rounded-full tw-border tw-px-5 tw-py-2 tw-text-sm ${on ? 'tw-border-brand tw-bg-brand tw-text-white' : 'tw-bg-white tw-text-[#444444]'}`;
  return (
    <div className="tw-mx-auto tw-max-w-6xl tw-space-y-10 tw-p-4 md:tw-p-8">
      <div ref={top} className="tw-scroll-mt-32 tw-space-y-5">
        <div>
          <div className="tw-flex tw-flex-wrap tw-items-center tw-gap-3"><h1 className="tw-text-3xl tw-font-medium tw-text-[#444444]">{t('Physiotherapy')}</h1><AiBadge kind="camera" /></div>
          <p className="tw-mt-2 tw-text-sm tw-text-slate-500">{t('General exercises, not a treatment plan. Stop if you feel pain or dizziness, and ask your doctor first after an injury or surgery.')}</p>
        </div>
        <Prescribed />
        <div className="tw-grid tw-grid-cols-1 tw-items-start tw-gap-5 lg:tw-grid-cols-2">
          <CameraStage tracking={session.running ? key : null} onUpdate={onUpdate} />
          <Panel e={exercise} session={session} tip={cue ? pick(cue.en, cue.ar) : ''} />
        </div>
      </div>
      <TileSection title={t('Choose Your Exercises')} lead={t('Filter by the part of the body you want to work on.')}>
        <div role="group" aria-label={t('Target area')} className="tw-flex tw-flex-wrap tw-gap-2">
          <button type="button" aria-pressed={!area} onClick={() => setArea(null)} className={chip(!area)}>{t('All')}</button>
          {AREA_KEYS.map((a) => <button key={a} type="button" aria-pressed={area === a} onClick={() => setArea(a)} className={chip(area === a)}>{t(AREAS[a][0])}</button>)}
        </div>
        <div className="tw-grid tw-gap-5 sm:tw-grid-cols-2 lg:tw-grid-cols-3">
          {LIBRARY.filter((e) => !area || e.area === area).map((e) => <ExerciseCard key={e.key} e={e} tone={AREA_KEYS.indexOf(e.area)} chosen={e.key === key} onChoose={() => choose(e.key)} />)}
        </div>
      </TileSection>
    </div>
  );
}
