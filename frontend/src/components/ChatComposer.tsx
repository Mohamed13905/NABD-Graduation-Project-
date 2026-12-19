import { Mic, Paperclip, Send, Trash2 } from 'lucide-react';
import { useEffect, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import { toAttachment, type Attachment } from '../api';
import { useLang } from '../i18n';
import { clock } from './duration';
import { ErrorNote } from './ui';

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
  const picker = useRef<HTMLInputElement>(null);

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
  const pick = (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    try {
      void send('', toAttachment(file));
    } catch (err) {
      setError(err);
    }
  };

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
      <div className="d-flex align-items-center gap-3 p-2 border border-danger rounded-4">
        <span className="spinner-grow spinner-grow-sm text-danger" aria-hidden />
        <span className="flex-grow-1" role="timer">{t('Recording')} <span dir="ltr">{clock(seconds)}</span></span>
        <button type="button" className="btn btn-outline-secondary" aria-label={t('Discard recording')} onClick={() => stop(false)}><Trash2 size={18} /></button>
        <button type="button" className="btn btn-primary" aria-label={t('Send recording')} onClick={() => stop(true)}><Send size={18} /></button>
      </div>
    );
  }
  return (
    <form onSubmit={submit} className="d-flex flex-column gap-2">
      <ErrorNote error={error} />
      <div className="d-flex gap-2">
        <input ref={picker} type="file" hidden accept="image/jpeg,image/png,image/webp,video/mp4,video/webm,application/pdf" onChange={pick} data-testid="file" />
        <button type="button" className="btn btn-outline-secondary" aria-label={t('Attach a file')} disabled={busy} onClick={() => picker.current?.click()}><Paperclip size={18} /></button>
        <input className="form-control rounded-pill" dir="auto" aria-label={placeholder} placeholder={placeholder} value={text} maxLength={2000} onChange={(e) => setText(e.target.value)} />
        <button type="button" className="btn btn-outline-secondary" aria-label={t('Record a voice note')} disabled={busy} onClick={() => void start()}><Mic size={18} /></button>
        <button className="btn btn-primary" aria-label={t('Send')} disabled={busy || !text.trim()}><Send size={18} /></button>
      </div>
    </form>
  );
}
