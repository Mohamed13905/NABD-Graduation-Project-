import { useMutation } from '@tanstack/react-query';
import { Bone, Brain, CircleDashed, ScanLine, Waves, type LucideIcon } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { FileDropzone } from '../../components/FileDropzone';
import { Btn, Card, ErrorNote, Tag } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { analysisService, type Modality, type ScanFinding, type ScanReport } from '../../services/analysisService';
import { LabToolPage } from './CheckLabsPage';
import { SAMPLE_SCAN } from './sampleScan';
import { SendToDoctor } from './SendToDoctor';

const MODALITIES: Record<Modality, [string, LucideIcon]> = {
  xray: [tk('X-ray'), Bone],
  ct: [tk('CT scan'), CircleDashed],
  mri: [tk('MRI'), Brain],
  ultrasound: [tk('Ultrasound'), Waves],
};
const FLAGS: Record<ScanFinding['flag'], [string, string]> = {
  normal: [tk('Normal'), 'tw-bg-[#2FB67C]/20'],
  attention: [tk('Needs attention'), 'tw-bg-[#E0575B]/20'],
  unclear: [tk('Unclear'), 'tw-bg-[#F2A93B]/25'],
};

const Block = ({ title, children }: { title: string; children: ReactNode }) => <div className="tw-space-y-2 tw-border-t tw-pt-3"><h3 className="tw-font-medium">{title}</h3>{children}</div>;

/** Findings, summary and next step. Every part shows a dash until there is a report. */
function Report({ report }: { report: ScanReport | null }) {
  const { t } = useLang();
  const none = <p className="tw-text-slate-500">—</p>;
  return (
    <div className="tw-space-y-3 tw-text-sm">
      <Block title={t('Findings')}>
        {report ? <ul className="tw-space-y-2">{report.findings.map((f) => <li key={f.area} className="tw-flex tw-items-start tw-justify-between tw-gap-3"><span><span className="tw-font-medium">{f.area}: </span>{f.detail}</span><Tag c={`tw-shrink-0 ${FLAGS[f.flag][1]}`}>{t(FLAGS[f.flag][0])}</Tag></li>)}</ul> : none}
      </Block>
      <Block title={t('Summary')}>{report ? <p>{report.summary}</p> : none}</Block>
      <Block title={t('Next step')}>{report ? <p>{report.nextStep}</p> : none}</Block>
    </div>
  );
}

export function RadiologyPage() {
  const { t, lang } = useLang();
  const [modality, setModality] = useState<Modality>('xray');
  const [file, setFile] = useState<File | null>(null);
  const [sample, setSample] = useState(false);
  const analyze = useMutation({ mutationFn: (f: File) => analysisService.scan(f, modality, lang) });
  const change = (f: File | null) => { setFile(f); setSample(false); analyze.reset(); };
  const notConnected = analyze.isSuccess && analyze.data === null;
  return (
    <LabToolPage badge="vision" title={t('Radiology & Imaging Scans')} lead={t('Choose the type of scan, add the picture, then send it to a doctor.')}>
      <Card cls="tw-space-y-5 tw-p-6">
        <div role="group" aria-label={t('Type of scan')} className="tw-grid tw-grid-cols-2 tw-gap-3 sm:tw-grid-cols-4">
          {(Object.keys(MODALITIES) as Modality[]).map((m) => {
            const [label, Icon] = MODALITIES[m];
            return <button key={m} type="button" aria-pressed={modality === m} onClick={() => { setModality(m); analyze.reset(); }} className={`tw-flex tw-flex-col tw-items-center tw-gap-2 tw-rounded-2xl tw-border-2 tw-p-4 tw-text-sm tw-transition ${modality === m ? 'tw-border-brand tw-bg-brand-soft tw-text-[#444444]' : 'hover:tw-border-brand2'}`}><span className="tw-text-brand"><Icon size={28} strokeWidth={1.5} aria-hidden /></span>{t(label)}</button>;
          })}
        </div>
        <FileDropzone label={t('Drop your scan here, or click to choose it')} file={file} onChange={change} />
        <Btn cls="tw-w-full" disabled={!file || analyze.isPending} onClick={() => file && analyze.mutate(file)}><ScanLine size={16} aria-hidden />{analyze.isPending ? t('Analyzing…') : t('Analyze with AI')}</Btn>
      </Card>
      <Card cls="tw-space-y-4 tw-p-6">
        <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2">
          <h2 className="tw-text-lg tw-font-medium">{t('AI findings')}</h2>
          {!file && <Btn k="o" cls="!tw-px-3 !tw-py-1.5 tw-text-xs" aria-pressed={sample} onClick={() => setSample(!sample)}>{sample ? t('Hide the sample') : t('Show a sample report')}</Btn>}
        </div>
        {sample && <div role="note" className="tw-rounded-xl tw-bg-[#F2A93B]/30 tw-p-3 tw-text-sm tw-font-medium">{t('SAMPLE ONLY. This is not your result, and it was not made from any scan.')}</div>}
        {notConnected && <div role="status" className="tw-rounded-xl tw-bg-[#F2A93B]/25 tw-p-3 tw-text-sm">{t('AI reading is not connected yet, so nothing was analysed. Send the file to a doctor instead.')}</div>}
        <ErrorNote error={analyze.error} />
        <Report report={sample ? SAMPLE_SCAN[lang] : analyze.data ?? null} />
        {file && <div className="tw-space-y-2 tw-border-t tw-pt-4"><h3 className="tw-font-medium">{t('Doctor’s review')}</h3><SendToDoctor key={`${file.name}${file.lastModified}${modality}`} file={file} kind="radiology" note={t(MODALITIES[modality][0])} /></div>}
        <p className="tw-text-xs tw-text-slate-500">{t('AI can make mistakes and never replaces a doctor.')}</p>
      </Card>
    </LabToolPage>
  );
}
