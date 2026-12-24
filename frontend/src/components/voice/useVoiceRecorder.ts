import { useCallback, useEffect, useRef, useState } from 'react';
import type { VoiceRecording } from '../../services/voiceService';

export type VoiceProblem = 'unsupported' | 'denied' | 'no_microphone' | 'failed' | 'too_short';

const MIN_MS = 1000;
const MAX_MS = 120_000;
/** Best first. All of them are types the server accepts. */
const TYPES: [string, string][] = [['audio/webm;codecs=opus', 'webm'], ['audio/mp4', 'm4a'], ['audio/ogg;codecs=opus', 'ogg']];

const isSupported = () => typeof MediaRecorder !== 'undefined' && !!navigator.mediaDevices?.getUserMedia;

const problemOf = (e: unknown): VoiceProblem => {
  const name = (e as Error)?.name;
  return name === 'NotAllowedError' || name === 'SecurityError' ? 'denied' : name === 'NotFoundError' ? 'no_microphone' : 'failed';
};

interface Take { recorder: MediaRecorder; startedAt: number; then: 'send' | 'discard' | null }

/** Records from the microphone. `onRecorded` runs once for each recording the user keeps. */
export function useVoiceRecorder(onRecorded: (r: VoiceRecording) => void) {
  const [state, setState] = useState<'idle' | 'requesting' | 'recording'>('idle');
  const [seconds, setSeconds] = useState(0);
  const [problem, setProblem] = useState<VoiceProblem | null>(null);
  const take = useRef<Take | null>(null);
  // Changes when the user leaves, so a late permission answer or stop event is ignored.
  const run = useRef(0);
  const report = useRef(onRecorded);
  useEffect(() => { report.current = onRecorded; });

  const finish = useCallback((then: 'send' | 'discard') => {
    const t = take.current;
    if (!t || t.then) return;
    t.then = then;
    if (t.recorder.state !== 'inactive') t.recorder.stop();
  }, []);

  const start = async () => {
    if (state !== 'idle') return;
    setProblem(null);
    if (!isSupported()) return setProblem('unsupported');
    const mine = ++run.current;
    setState('requesting');
    let stream: MediaStream | undefined;
    const release = () => stream?.getTracks().forEach((track) => track.stop());
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      if (mine !== run.current) return release();
      const type = TYPES.find(([mime]) => MediaRecorder.isTypeSupported?.(mime));
      const recorder = new MediaRecorder(stream, type && { mimeType: type[0] });
      const chunks: Blob[] = [];
      const t: Take = { recorder, startedAt: performance.now(), then: null };
      recorder.ondataavailable = (e) => { if (e.data.size) chunks.push(e.data); };
      recorder.onstop = () => {
        const ms = performance.now() - t.startedAt;
        release();
        if (mine !== run.current) return;
        take.current = null;
        setState('idle');
        if (t.then === 'discard') return;
        // Stopped by itself, such as when the microphone was unplugged.
        if (!t.then) return setProblem('failed');
        if (ms < MIN_MS || !chunks.length) return setProblem('too_short');
        const file = new File(chunks, `voice-note.${type?.[1] ?? 'webm'}`, { type: recorder.mimeType || 'audio/webm' });
        report.current({ file, durationSec: Math.round(ms / 1000) });
      };
      recorder.start();
      take.current = t;
      setSeconds(0);
      setState('recording');
    } catch (e) {
      release();
      if (mine !== run.current) return;
      setState('idle');
      setProblem(problemOf(e));
    }
  };

  useEffect(() => {
    if (state !== 'recording') return;
    const timer = setInterval(() => {
      const ms = performance.now() - (take.current?.startedAt ?? performance.now());
      setSeconds(Math.floor(ms / 1000));
      if (ms >= MAX_MS) finish('send');
    }, 250);
    return () => clearInterval(timer);
  }, [state, finish]);

  // Leaving the page turns the microphone off without sending.
  useEffect(() => () => { run.current += 1; finish('discard'); }, [finish]);

  return { state, seconds, problem, start, send: () => finish('send'), discard: () => finish('discard') };
}
