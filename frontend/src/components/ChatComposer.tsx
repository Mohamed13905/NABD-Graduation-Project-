import { Paperclip, Send } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { toAttachment, type Attachment } from '../api';
import { useLang } from '../i18n';
import { transcribe, type VoiceRecording } from '../services/voiceService';
import { Btn, ErrorNote, useFilePicker } from './ui';
import { AudioMessageBubble } from './voice/AudioMessageBubble';
import { VoiceRecorder } from './voice/VoiceRecorder';

/** Text, file and voice input for every chat. If onSend fails, the typed text or the recording stays so the user can retry. */
export function ChatComposer({ placeholder, onSend }: { placeholder: string; onSend: (text: string, attachment?: Attachment) => Promise<void> }) {
  const { t, lang } = useLang();
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [unsent, setUnsent] = useState<{ text: string; attachment: Attachment } | null>(null);

  const send = async (value: string, attachment?: Attachment): Promise<boolean> => {
    setBusy(true);
    setError(null);
    try {
      await onSend(value, attachment);
      if (!attachment) setText('');
      return true;
    } catch (e) {
      setError(e);
      return false;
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
  const sendVoice = async (voice: { text: string; attachment: Attachment }) => setUnsent((await send(voice.text, voice.attachment)) ? null : voice);
  const recorded = async (r: VoiceRecording) => {
    try {
      const attachment = toAttachment(r.file, r.durationSec);
      setBusy(true);
      await sendVoice({ text: await transcribe(r, lang), attachment });
    } catch (err) {
      setBusy(false);
      setError(err);
    }
  };

  return (
    <VoiceRecorder disabled={busy || !!unsent} onRecorded={(r) => void recorded(r)}>
      {(mic) => (
        <form onSubmit={submit} className="tw-flex tw-flex-wrap tw-gap-2">
          {!!error && <div className="tw-w-full"><ErrorNote error={error} /></div>}
          {unsent && (
            <div className="tw-flex tw-w-full tw-flex-wrap tw-items-center tw-gap-2 tw-rounded-xl tw-border tw-p-2">
              <AudioMessageBubble url={unsent.attachment.url} durationSec={unsent.attachment.durationSec} />
              <span className="tw-flex-1" />
              <Btn k="o" cls="!tw-px-3 !tw-py-1.5 tw-text-xs" disabled={busy} onClick={() => { setUnsent(null); setError(null); }}>{t('Discard recording')}</Btn>
              <Btn cls="!tw-px-3 !tw-py-1.5 tw-text-xs" disabled={busy} onClick={() => void sendVoice(unsent)}>{t('Send again')}</Btn>
            </div>
          )}
          {picker}
          <button type="button" aria-label={t('Attach image or PDF')} title={t('Attach image or PDF')} disabled={busy} onClick={openPicker} className="tw-rounded-full tw-border tw-p-2.5"><Paperclip size={18} aria-hidden /></button>
          <input className="tw-min-w-0 tw-flex-1 tw-rounded-full tw-border tw-px-4 tw-text-sm" dir="auto" aria-label={placeholder} placeholder={placeholder} value={text} maxLength={2000} onChange={(e) => setText(e.target.value)} />
          {mic}
          <Btn k="n" type="submit" cls="!tw-px-3" aria-label={t('Send')} disabled={busy}><Send size={16} aria-hidden /></Btn>
        </form>
      )}
    </VoiceRecorder>
  );
}
