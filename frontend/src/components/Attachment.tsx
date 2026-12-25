import { FileText } from 'lucide-react';
import type { Attachment } from '../api';
import { useFileUrl } from '../services/fileService';
import { AudioMessageBubble } from './voice/AudioMessageBubble';

export function AttachmentView({ a: given, mine, at }: { a: Attachment; mine?: boolean; at?: string }) {
  const a = { ...given, url: useFileUrl(given.url) };
  if (a.kind === 'voice') return <AudioMessageBubble url={a.url} durationSec={a.durationSec} mine={mine} at={at} />;
  if (a.url && a.kind === 'image') return <img src={a.url} alt={a.name} className="tw-max-h-48 tw-rounded-lg" />;
  if (a.url && a.kind === 'video') return <video controls src={a.url} className="tw-max-h-48 tw-rounded-lg" />;
  const name = <><FileText size={16} aria-hidden /><span dir="auto">{a.name}</span></>;
  // Downloaded, never opened, so an uploaded file can never run as a page of this site.
  return a.url ? <a href={a.url} download={a.name} rel="noreferrer" className="tw-flex tw-items-center tw-gap-2">{name}</a> : <div className="tw-flex tw-items-center tw-gap-2">{name}</div>;
}

/** One chat bubble, with a file, text or both. `at` puts the time on voice notes, for chats that show no times. */
export function Bubble({ mine, text, attachment, at }: { mine?: boolean; text?: string; attachment?: Attachment; at?: string }) {
  return (
    <div className={`tw-max-w-[85%] tw-space-y-1 tw-rounded-2xl tw-px-3 tw-py-2 tw-text-sm ${mine ? 'tw-ms-auto tw-bg-brand tw-text-white' : 'tw-bg-brand-soft tw-text-[#444444]'}`}>
      {attachment && <AttachmentView a={attachment} mine={mine} at={at} />}
      {text && <div dir="auto" className="prewrap">{text}</div>}
    </div>
  );
}

/** File tile with a preview, used for a patient's documents. */
export function DocTile({ a: given, small }: { a: Attachment; small?: boolean }) {
  const a = { ...given, url: useFileUrl(given.url) };
  return (
    <a href={a.url} target="_blank" rel="noreferrer" download={a.kind === 'image' ? undefined : a.name} className={`tw-overflow-hidden tw-border ${small ? 'tw-rounded-xl' : 'tw-rounded-2xl tw-bg-white tw-shadow-sm'}`}>
      <div className={`tw-flex tw-items-center tw-justify-center tw-bg-brand-soft tw-text-brand ${small ? 'tw-h-24' : 'tw-h-28'}`}>{a.url && a.kind === 'image' ? <img src={a.url} alt="" className="tw-h-full tw-w-full tw-object-cover" /> : <FileText size={small ? 30 : 34} aria-hidden />}</div>
      <div className="tw-truncate tw-p-2 tw-text-xs">{a.name}</div>
    </a>
  );
}
