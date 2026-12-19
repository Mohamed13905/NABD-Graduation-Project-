import { FileText, Image, Mic, Video } from 'lucide-react';
import type { Attachment } from '../api';
import { useLang } from '../i18n';
import { clock } from './duration';

const ICON = { image: Image, voice: Mic, video: Video, file: FileText };

export function AttachmentView({ a }: { a: Attachment }) {
  const { t } = useLang();
  const Icon = ICON[a.kind];
  return (
    <div>
      {a.url && a.kind === 'image' && <img src={a.url} alt={a.name} className="img-fluid rounded" style={{ maxHeight: '16rem' }} />}
      {a.url && a.kind === 'video' && <video src={a.url} controls className="mw-100" />}
      {a.url && a.kind === 'voice' && <audio src={a.url} controls className="mw-100" />}
      <div className="d-flex align-items-center gap-2 small mt-1">
        <Icon size={16} aria-hidden />
        <span className="text-break" dir="auto">{a.kind === 'voice' ? `${t('Voice note')} ${clock(a.durationSec ?? 0)}` : a.name}</span>
        {a.url && a.kind === 'file' && <a href={a.url} target="_blank" rel="noreferrer" className="text-reset">{t('Open')}</a>}
      </div>
    </div>
  );
}
