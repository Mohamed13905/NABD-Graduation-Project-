import { Mic, Paperclip, Send, Trash2 } from 'lucide-react';
import { useEffect, useRef, useState, type FormEvent } from 'react';
import { toAttachment, type Attachment } from '../api';
import { useLang } from '../i18n';
import { clock } from './duration';
import { Btn, ErrorNote, useFilePicker } from './ui';

const MAX_SECONDS = 120;

/** Text, file and voice input. If onSend fails, the typed text stays so the user can retry. */
export function ChatComposer({ placeholder, onSend }: { placeholder: string; onSend: (text: string, attachment?: Attachment) => Promise<void> }) {
  const { t } = useLang();
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [seconds, setSeconds] = useState<number | null>(null);
  const recorder = useRef<MediaRecorder | null>(null);
  const mounted = useRef(true);
  const keep = useRef(false);
  const elapsed = useRef(0);

  const send = async (value: string, attachment?: Attachment) => {
    setBusy(true);
    setError(null);
    try {
      await onSend(value, attachment);
      if (!attachment) setText('');
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };
  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (text.trim() && !busy) void send(text);
  };
  const [picker, openPicker] = useFilePicker('image/jpeg,image/png,image/webp,video/mp4,video/webm,application/pdf', ([file]) => {
    try {
      void send('', toAttachment(file));
    } catch (err) {
      setError(err);
    }
  });

  const stop = (sendIt: boolean) => {
    keep.current = sendIt;
    recorder.current?.stop();
  };
  const start = async () => {
    setError(null);
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      // The user may have left while the permission prompt was open.
      if (!mounted.current) return stream.getTracks().forEach((track) => track.stop());
      const rec = new MediaRecorder(stream);
      const chunks: Blob[] = [];
      rec.ondataavailable = (e) => chunks.push(e.data);
      rec.onstop = () => {
        stream.getTracks().forEach((track) => track.stop());
        recorder.current = null;
        setSeconds(null);
        if (keep.current) void send('', toAttachment(new File(chunks, 'voice-note', { type: rec.mimeType || 'audio/webm' }), elapsed.current));
      };
      recorder.current = rec;
      elapsed.current = 0;
      rec.start();
      setSeconds(0);
    } catch {
      setError(new Error(t('Microphone unavailable. Allow access and try again.')));
    }
  };
  const recording = seconds !== null;
  useEffect(() => {
    if (!recording) return;
    const timer = setInterval(() => {
      elapsed.current += 1;
      setSeconds(elapsed.current);
      if (elapsed.current >= MAX_SECONDS) {
        keep.current = true;
        recorder.current?.stop();
      }
    }, 1000);
    return () => clearInterval(timer);
  }, [recording]);
  // Leaving the page turns the microphone off without sending.
  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
      keep.current = false;
      recorder.current?.stop();
    };
  }, []);

  if (recording) {
    return (
      <div className="tw-flex tw-items-center tw-gap-3 tw-rounded-xl tw-border tw-border-[#E0575B] tw-p-2">
        <span className="tw-h-3 tw-w-3 tw-animate-pulse tw-rounded-full tw-bg-[#E0575B]" />
        <span className="tw-w-10 tw-text-sm tw-tabular-nums" role="timer" dir="ltr">{clock(seconds)}</span>
        <div className="tw-flex tw-h-6 tw-flex-1 tw-items-center tw-gap-0.5" aria-hidden>{Array.from({ length: 26 }, (_, i) => <span key={i} className="tw-w-1 tw-rounded tw-bg-[#0B8FAC]" style={{ height: '100%', animation: 'wv .9s ease-in-out infinite', animationDelay: `${i * 60}ms` }} />)}</div>
        <button type="button" className="tw-p-2 tw-text-slate-500" aria-label={t('Discard recording')} onClick={() => stop(false)}><Trash2 size={18} /></button>
        <Btn cls="!tw-px-3 !tw-py-2" aria-label={t('Send recording')} onClick={() => stop(true)}><Send size={16} /></Btn>
      </div>
    );
  }
  return (
    <form onSubmit={submit} className="tw-flex tw-flex-wrap tw-gap-2">
      {!!error && <div className="tw-w-full"><ErrorNote error={error} /></div>}
      {picker}
      <button type="button" title={t('Attach image or PDF')} disabled={busy} onClick={openPicker} className="tw-rounded-full tw-border tw-p-2.5"><Paperclip size={18} /></button>
      <input className="tw-min-w-0 tw-flex-1 tw-rounded-full tw-border tw-px-4 tw-text-sm" dir="auto" aria-label={placeholder} placeholder={placeholder} value={text} maxLength={2000} onChange={(e) => setText(e.target.value)} />
      <button type="button" title={t('Record voice note')} disabled={busy} onClick={() => void start()} className="tw-rounded-full tw-border tw-p-2.5"><Mic size={18} /></button>
      <Btn k="n" type="submit" cls="!tw-px-3" aria-label={t('Send')} disabled={busy}><Send size={16} /></Btn>
    </form>
  );
}
