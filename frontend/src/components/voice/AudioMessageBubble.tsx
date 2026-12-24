import { Pause, Play } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { useLang } from '../../i18n';
import { clock } from '../duration';

/** The player that is running now. Starting another one pauses it. */
let playing: HTMLAudioElement | null = null;

/**
 * Plays one voice note inside a chat bubble. Without `url`, the file is still loading or no longer on this device.
 * @param at when it was sent. Leave out where the chat shows the time itself.
 */
export function AudioMessageBubble({ url, durationSec, mine, at }: { url?: string; durationSec?: number; mine?: boolean; at?: string }) {
  const { t, time } = useLang();
  const audio = useRef<HTMLAudioElement>(null);
  const [on, setOn] = useState(false);
  const [position, setPosition] = useState(0);
  const [length, setLength] = useState(durationSec ?? 0);
  const [failed, setFailed] = useState(false);
  // Chrome does not know how long its own recordings are until it has looked for the end.
  const measuring = useRef(false);
  useEffect(() => { setFailed(false); setPosition(0); }, [url]);
  useEffect(() => {
    const el = audio.current;
    return () => { el?.pause(); if (playing === el) playing = null; };
  }, [url]);

  const measured = (el: HTMLAudioElement) => {
    if (!Number.isFinite(el.duration)) {
      if (!measuring.current) { measuring.current = true; el.currentTime = 1e7; }
      return;
    }
    setLength(el.duration);
    if (measuring.current) { measuring.current = false; el.currentTime = 0; }
  };
  const toggle = () => {
    const el = audio.current;
    if (!el) return;
    if (on) return el.pause();
    if (playing !== el) playing?.pause();
    playing = el;
    // Pausing before it starts rejects too, which is not a failure.
    el.play()?.catch((e: Error) => { if (e.name !== 'AbortError') setFailed(true); });
  };
  const seek = (to: number) => { if (audio.current) audio.current.currentTime = to; setPosition(to); };

  const ready = !!url && !failed;
  const label = on ? t('Pause voice note') : t('Play voice note');
  return (
    // Players run left to right in Arabic too.
    <div role="group" aria-label={t('Voice note')} dir="ltr" className="tw-w-60 tw-max-w-full">
      {url && (
        <audio
          key={url} ref={audio} src={url} preload="metadata"
          onLoadedMetadata={(e) => measured(e.currentTarget)} onDurationChange={(e) => measured(e.currentTarget)}
          onTimeUpdate={(e) => { if (!measuring.current) setPosition(e.currentTarget.currentTime); }}
          onPlay={() => setOn(true)} onPause={() => setOn(false)} onEnded={() => { setOn(false); if (!measuring.current) seek(0); }} onError={() => setFailed(true)}
        />
      )}
      <div className="tw-flex tw-items-center tw-gap-2">
        <button type="button" aria-label={label} title={label} disabled={!ready} onClick={toggle} className={`tw-flex tw-h-9 tw-w-9 tw-shrink-0 tw-items-center tw-justify-center tw-rounded-full tw-transition disabled:tw-opacity-50 ${mine ? 'tw-bg-white/25 hover:tw-bg-white/40' : 'tw-bg-brand tw-text-white hover:tw-bg-brand-deep'}`}>{on ? <Pause size={16} aria-hidden /> : <Play size={16} aria-hidden />}</button>
        <div className="tw-min-w-0 tw-flex-1">
          <input type="range" min={0} max={Math.max(length, 0.1)} step={0.1} value={Math.min(position, length)} disabled={!ready} onChange={(e) => seek(Number(e.target.value))} aria-label={t('Position in the voice note')} aria-valuetext={`${clock(position)} / ${clock(length)}`} className="audio-seek" />
          <div className="tw-flex tw-justify-between tw-text-[11px] tw-tabular-nums tw-opacity-80">
            <span>{on || position > 0 ? `${clock(position)} / ${clock(length)}` : clock(length)}</span>
            {at && <time dateTime={at}>{time(at)}</time>}
          </div>
        </div>
      </div>
      {failed && <div dir="auto" className="tw-mt-1 tw-text-xs">{t('This voice note could not be played.')}</div>}
    </div>
  );
}
