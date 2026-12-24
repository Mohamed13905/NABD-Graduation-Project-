import { Mic, Send, Trash2 } from 'lucide-react';
import type { ReactNode } from 'react';
import { tk, useLang } from '../../i18n';
import type { VoiceRecording } from '../../services/voiceService';
import { clock } from '../duration';
import { Btn, ErrorNote } from '../ui';
import { useVoiceRecorder, type VoiceProblem } from './useVoiceRecorder';

const PROBLEM: Record<VoiceProblem, string> = {
  unsupported: tk('This browser cannot record audio. Try a recent version of Chrome, Edge, Firefox or Safari.'),
  denied: tk('Microphone access is blocked. Allow it in your browser settings and try again.'),
  no_microphone: tk('No microphone was found. Connect one and try again.'),
  failed: tk('Microphone unavailable. Allow access and try again.'),
  too_short: tk('That recording was too short. Record for at least one second.'),
};

/**
 * Adds voice notes to any message box. `children` receives the microphone button to place inside the box.
 * While recording, the timer with its discard and send buttons takes the place of the box.
 */
export function VoiceRecorder({ disabled, onRecorded, children }: { disabled?: boolean; onRecorded: (r: VoiceRecording) => void; children: (mic: ReactNode) => ReactNode }) {
  const { t } = useLang();
  const voice = useVoiceRecorder(onRecorded);
  if (voice.state === 'recording') {
    return (
      <div role="group" aria-label={t('Recording a voice note')} className="tw-flex tw-items-center tw-gap-3 tw-rounded-xl tw-border tw-border-[#E0575B] tw-p-2">
        <span className="nabd-pulse tw-h-3 tw-w-3 tw-shrink-0 tw-rounded-full tw-bg-[#E0575B]" aria-hidden />
        <span className="tw-w-10 tw-text-sm tw-tabular-nums" role="timer" dir="ltr">{clock(voice.seconds)}</span>
        <div className="tw-flex tw-h-6 tw-min-w-0 tw-flex-1 tw-items-center tw-gap-0.5 tw-overflow-hidden" aria-hidden>{Array.from({ length: 26 }, (_, i) => <span key={i} className="nabd-wave tw-w-1 tw-shrink-0 tw-rounded tw-bg-brand" style={{ animationDelay: `${i * 60}ms` }} />)}</div>
        <button type="button" className="tw-p-2 tw-text-slate-500" aria-label={t('Discard recording')} title={t('Discard recording')} onClick={voice.discard}><Trash2 size={18} aria-hidden /></button>
        <Btn autoFocus cls="!tw-px-3 !tw-py-2" aria-label={t('Stop and send')} title={t('Stop and send')} onClick={voice.send}><Send size={16} aria-hidden /></Btn>
      </div>
    );
  }
  const label = t('Record voice note');
  return (
    <div className="tw-space-y-2">
      {voice.problem && <ErrorNote error={new Error(PROBLEM[voice.problem])} />}
      {children(<button type="button" aria-label={label} title={label} disabled={disabled || voice.state === 'requesting'} onClick={() => void voice.start()} className="tw-rounded-full tw-border tw-p-2.5 disabled:tw-opacity-40"><Mic size={18} aria-hidden /></button>)}
    </div>
  );
}
