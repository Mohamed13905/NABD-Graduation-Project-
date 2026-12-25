import { Camera, CameraOff, FlipHorizontal2 } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Btn } from '../../components/ui';
import { useLang } from '../../i18n';
import { poseTracker, type PoseUpdate } from '../../services/poseTrackingService';
import { CAMERA_LABEL, useCamera } from '../physio/useCamera';

/**
 * The live picture, with a canvas over it for a pose tracker to draw on.
 * The tracker runs only while the camera is on and `tracking` names an exercise.
 */
export function CameraStage({ tracking, onUpdate }: { tracking: string | null; onUpdate: (u: PoseUpdate) => void }) {
  const { t } = useLang();
  const { state, video, start, stop } = useCamera();
  const [mirror, setMirror] = useState(true);
  const overlay = useRef<HTMLCanvasElement>(null);
  const report = useRef(onUpdate);
  useEffect(() => { report.current = onUpdate; });
  const live = state === 'granted';
  useEffect(() => {
    const tracker = poseTracker();
    if (!tracker || !live || !tracking || !video.current || !overlay.current) return;
    return tracker.track({ video: video.current, overlay: overlay.current, exerciseKey: tracking, onUpdate: (u) => report.current(u) });
  }, [live, tracking, video]);
  const failed = state === 'denied' || state === 'unavailable';
  return (
    <div className="tw-space-y-3">
      <div className="tw-relative tw-aspect-[4/3] tw-overflow-hidden tw-rounded-3xl tw-bg-[#333333]">
        {live ? (
          // Mirrored together, so what the tracker draws stays on the body.
          <div className={`tw-absolute tw-inset-0 ${mirror ? '-tw-scale-x-100' : ''}`} data-mirrored={mirror}>
            <video ref={video} autoPlay muted playsInline aria-label={t('Live camera')} className="tw-h-full tw-w-full tw-object-cover" />
            <canvas ref={overlay} className="tw-pointer-events-none tw-absolute tw-inset-0 tw-h-full tw-w-full" aria-hidden />
          </div>
        ) : (
          <div role={failed ? 'alert' : undefined} className="tw-flex tw-h-full tw-flex-col tw-items-center tw-justify-center tw-gap-3 tw-p-6 tw-text-center tw-text-sm tw-text-white/80">
            {failed ? <CameraOff size={48} aria-hidden /> : <Camera size={48} aria-hidden />}
            <div>{state === 'idle' ? t('Turn on the camera to see yourself while you exercise.') : t(CAMERA_LABEL[state])}</div>
            {failed && <div className="tw-text-xs">{t('You can still exercise with the timer and counter.')}</div>}
          </div>
        )}
        {live && <span className="tw-absolute tw-start-3 tw-top-3 tw-flex tw-items-center tw-gap-2 tw-rounded-full tw-bg-black/60 tw-px-3 tw-py-1 tw-text-xs tw-text-white"><span className="nabd-pulse tw-h-2 tw-w-2 tw-rounded-full tw-bg-[#E0575B]" aria-hidden />{t('Live')}</span>}
      </div>
      <div className="tw-flex tw-flex-wrap tw-gap-2">
        {live ? <Btn k="d" aria-label={t('Stop camera')} onClick={stop}><CameraOff size={16} aria-hidden />{t('Stop camera')}</Btn>
          : <Btn aria-label={t('Start camera')} disabled={state === 'requesting'} onClick={() => void start()}><Camera size={16} aria-hidden />{t('Start camera')}</Btn>}
        <Btn k="o" aria-label={t('Mirror the picture')} aria-pressed={mirror} onClick={() => setMirror(!mirror)}><FlipHorizontal2 size={16} aria-hidden />{mirror ? t('Mirror on') : t('Mirror off')}</Btn>
      </div>
      <p className="tw-text-xs tw-text-slate-500">{t('The picture stays on this screen. Nothing is recorded or sent.')}{!poseTracker() && <> {t('Automatic form tracking is not connected yet, so count your own reps.')}</>}</p>
    </div>
  );
}
