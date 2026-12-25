import { FileText, Upload, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useLang } from '../i18n';
import { ErrorNote, useFilePicker } from './ui';

const TYPES = ['image/jpeg', 'image/png', 'image/webp', 'application/pdf'];
const MAX_BYTES = 10 * 1024 * 1024;

/** Takes one image or PDF by click or drag and drop, and previews it. The same limits as the server's. */
export function FileDropzone({ label, file, onChange }: { label: string; file: File | null; onChange: (file: File | null) => void }) {
  const { t } = useLang();
  const [over, setOver] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [preview, setPreview] = useState<string | null>(null);
  useEffect(() => {
    if (!file?.type.startsWith('image/')) return setPreview(null);
    const url = URL.createObjectURL(file);
    setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [file]);
  const take = (f?: File) => {
    if (!f) return;
    if (!TYPES.includes(f.type)) return setError(new Error(t('Use a JPG, PNG, WebP or PDF file.')));
    if (f.size > MAX_BYTES) return setError(new Error(t('The file is larger than 10 MB.')));
    setError(null);
    onChange(f);
  };
  const [picker, open] = useFilePicker(TYPES.join(), ([f]) => take(f));
  return (
    <div className="tw-space-y-2">
      {picker}
      <div className="tw-relative" onDragOver={(e) => { e.preventDefault(); setOver(true); }} onDragLeave={() => setOver(false)} onDrop={(e) => { e.preventDefault(); setOver(false); take(e.dataTransfer.files[0]); }}>
        <button type="button" onClick={open} aria-label={file ? `${label}: ${file.name}` : label} className={`tw-flex tw-h-64 tw-w-full tw-flex-col tw-items-center tw-justify-center tw-gap-2 tw-overflow-hidden tw-rounded-2xl tw-border-2 tw-border-dashed tw-p-3 tw-text-slate-500 tw-transition hover:tw-border-brand ${over ? 'tw-border-brand tw-bg-brand-soft' : ''}`}>
          {file && preview ? <img src={preview} alt="" className="tw-h-full tw-w-full tw-object-contain" />
            : file ? <><FileText size={44} aria-hidden /><span dir="auto" className="tw-max-w-full tw-truncate tw-text-sm">{file.name}</span></>
            : <><span className="tw-text-brand"><Upload size={40} aria-hidden /></span><span className="tw-text-sm tw-font-medium">{label}</span><span className="tw-text-xs">{t('JPG, PNG, WebP or PDF, up to 10 MB')}</span></>}
        </button>
        {file && <button type="button" aria-label={t('Remove file')} title={t('Remove file')} onClick={() => onChange(null)} className="tw-absolute tw-end-2 tw-top-2 tw-rounded-full tw-bg-[#333333] tw-p-2 tw-text-white"><X size={16} aria-hidden /></button>}
      </div>
      <ErrorNote error={error} />
    </div>
  );
}
