import { useMutation, useQueryClient } from '@tanstack/react-query';
import { FileText, ScanLine, Upload } from 'lucide-react';
import { useEffect, useState } from 'react';
import { toAttachment, type Attachment, type DocumentKind } from '../../api';
import { useSpecialties } from '../../components/catalogue';
import { Btn, Card, ErrorNote, Page, toast, useFilePicker } from '../../components/ui';
import { useLang } from '../../i18n';
import { recordsService } from '../../services/recordsService';

export function UploadsPage() {
  const { t, pick } = useLang();
  const specialties = useSpecialties().data?.filter((s) => s.isBookable && s.isActive) ?? [];
  const qc = useQueryClient();
  const [file, setFile] = useState<{ preview: Attachment; raw: File } | null>(null);
  const [kind, setKind] = useState<DocumentKind>('lab');
  const [error, setError] = useState<unknown>(null);
  const [state, setState] = useState<'idle' | 'busy' | 'done'>('idle');
  const [key, setKey] = useState('');
  const [picker, openPicker] = useFilePicker('image/jpeg,image/png,image/webp,application/pdf', ([f]) => {
    setState('idle');
    setError(null);
    try { setFile({ preview: { ...toAttachment(f), url: URL.createObjectURL(f) }, raw: f }); } catch (e) { setError(e); }
  });
  // The preview's address is freed once another file replaces it or the page closes.
  useEffect(() => () => { if (file?.preview.url) URL.revokeObjectURL(file.preview.url); }, [file]);
  // No analysis runs: this step leads to the note that a doctor must review the file.
  useEffect(() => {
    if (state !== 'busy') return;
    const timer = setTimeout(() => setState('done'), 400);
    return () => clearTimeout(timer);
  }, [state]);
  const send = useMutation({
    mutationFn: (f: File) => recordsService.upload(f, { kind, specialtyKey: key }),
    onSuccess: () => { setFile(null); setState('idle'); toast(t('Sent to the doctor for review')); void qc.invalidateQueries({ queryKey: ['documents', 'mine'] }); },
  });
  const name = t('AI Radiology & Lab Analysis');
  return (
    <Page name={name}>
      <div className="tw-grid tw-gap-4 md:tw-grid-cols-2">
        <Card cls="tw-space-y-3">
          <div className="tw-font-medium">{name}</div>
          <p className="tw-text-sm tw-text-slate-500">{t('Upload an X-ray, MRI or lab test image for a preliminary explanation. No booking needed.')}</p>
          {picker}
          <button type="button" onClick={openPicker} className="tw-flex tw-h-52 tw-w-full tw-flex-col tw-items-center tw-justify-center tw-gap-2 tw-overflow-hidden tw-rounded-2xl tw-border-2 tw-border-dashed tw-text-slate-500">
            {file?.preview.kind === 'image' ? <img src={file.preview.url} alt={file.preview.name} className="tw-h-full tw-w-full tw-object-contain" /> : file ? <><FileText size={40} aria-hidden /><span className="tw-text-sm">{file.preview.name}</span></> : <><Upload size={36} aria-hidden /><span className="tw-text-sm">{t('Click to upload X-ray, MRI or lab image / PDF')}</span></>}
          </button>
          <ErrorNote error={error} />
          <Btn cls="tw-w-full" disabled={!file || state === 'busy'} onClick={() => setState('busy')}><ScanLine size={16} aria-hidden />{state === 'busy' ? t('Analyzing…') : t('Analyze with AI')}</Btn>
        </Card>
        <Card cls="tw-space-y-3">
          {state !== 'done' || !file ? <div className="tw-flex tw-h-full tw-min-h-[200px] tw-items-center tw-justify-center tw-text-sm tw-text-slate-500">{t('The result will appear here.')}</div> : (
            <div className="tw-space-y-3 tw-text-sm">
              <span className="tw-inline-flex tw-rounded-full tw-bg-[#F2A93B]/25 tw-px-3 tw-py-1 tw-text-xs">{t('Review Flag: awaiting integration')}</span>
              <p>{t('No automated analysis was run. Send the study to a doctor for review.')}</p>
              <select aria-label={t('Test type')} value={kind} onChange={(e) => setKind(e.target.value as DocumentKind)} className="tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm"><option value="lab">{t('Lab test')}</option><option value="radiology">{t('Radiology')}</option></select>
              <select aria-label={t('Which specialty should review it?')} value={key} onChange={(e) => setKey(e.target.value)} className="tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm"><option value="">{t('Which specialty should review it?')}</option>{specialties.map((s) => <option key={s.key} value={s.key}>{pick(s.nameEn, s.nameAr)}</option>)}</select>
              <ErrorNote error={send.error} />
              <Btn cls="tw-w-full" disabled={!key || send.isPending} onClick={() => send.mutate(file.raw)}>{t('Send to doctor')}</Btn>
            </div>
          )}
        </Card>
      </div>
    </Page>
  );
}
