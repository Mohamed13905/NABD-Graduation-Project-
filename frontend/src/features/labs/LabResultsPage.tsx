import { useMutation } from '@tanstack/react-query';
import { ArrowDown, ArrowUp, CheckCircle2, CircleHelp, Plus, ScanLine, Trash2, type LucideIcon } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { FileDropzone } from '../../components/FileDropzone';
import { Btn, Card, ErrorNote, Muted } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { analysisService, type LabReading } from '../../services/analysisService';
import { LabToolPage } from './CheckLabsPage';
import { flagOf, LAB_TESTS, rangeText, type LabFlag } from './labReference';
import { SendToDoctor } from './SendToDoctor';

/** One line of the table. Known tests keep their key, so the name follows the language. */
interface Row extends LabReading { id: string; key?: string }

const FLAGS: Record<LabFlag, [string, LucideIcon, string]> = {
  low: [tk('Low'), ArrowDown, 'tw-bg-[#F2A93B]/30'],
  normal: [tk('Normal'), CheckCircle2, 'tw-bg-[#2FB67C]/20'],
  high: [tk('High'), ArrowUp, 'tw-bg-[#E0575B]/20'],
  no_range: [tk('No range'), CircleHelp, 'tw-bg-[#DDDDDD]/60'],
};

function Flag({ flag }: { flag: LabFlag }) {
  const { t } = useLang();
  const [label, Icon, look] = FLAGS[flag];
  return <span data-flag={flag} className={`tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-px-2.5 tw-py-0.5 tw-text-xs tw-font-medium ${look}`}><Icon size={12} aria-hidden />{t(label)}</span>;
}

const toNumber = (v: string) => (v.trim() === '' ? undefined : Number(v));

function ManualEntry({ onAdd }: { onAdd: (r: Row) => void }) {
  const { t, pick } = useLang();
  const of = (key: string) => LAB_TESTS.find((x) => x.key === key)!;
  const blank = (key: string) => ({ key, value: '', low: String(of(key).low ?? ''), high: String(of(key).high ?? '') });
  const [f, setF] = useState(() => blank(LAB_TESTS[0].key));
  const test = of(f.key);
  const submit = (e: FormEvent) => {
    e.preventDefault();
    const value = toNumber(f.value);
    if (value === undefined) return;
    onAdd({ id: crypto.randomUUID(), key: f.key, name: test.nameEn, value, unit: test.unit, low: toNumber(f.low), high: toNumber(f.high) });
    setF({ ...f, value: '' });
  };
  const input = 'tw-mt-1 tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm';
  const field = (label: string, name: 'value' | 'low' | 'high', required = false) => <label className="tw-text-xs tw-text-slate-500">{label}<input type="number" step="any" min={0} dir="ltr" required={required} className={input} value={f[name]} onChange={(e) => setF({ ...f, [name]: e.target.value })} /></label>;
  return (
    <form onSubmit={submit} className="tw-space-y-3">
      <label className="tw-block tw-text-xs tw-text-slate-500">{t('Test')}<select className={input} value={f.key} onChange={(e) => setF(blank(e.target.value))}>{LAB_TESTS.map((x) => <option key={x.key} value={x.key}>{pick(x.nameEn, x.nameAr)} ({x.unit})</option>)}</select></label>
      <div className="tw-grid tw-grid-cols-3 tw-gap-2">{field(t('Your result'), 'value', true)}{field(t('Range from'), 'low')}{field(t('Range to'), 'high')}</div>
      <p className="tw-text-xs tw-text-slate-500">{t('Ranges differ between labs. Change them to the ones printed on your report.')}</p>
      <Btn type="submit" cls="tw-w-full"><Plus size={16} aria-hidden />{t('Add result')}</Btn>
    </form>
  );
}

/** What the table means in plain words. Written from fixed sentences, not by AI. */
function Summary({ rows, nameOf }: { rows: Row[]; nameOf: (r: Row) => string }) {
  const { t, pick } = useLang();
  const out = rows.map((r) => ({ r, flag: flagOf(r.value, r.low, r.high) })).filter((x) => x.flag === 'low' || x.flag === 'high');
  return (
    <div className="tw-space-y-2 tw-rounded-2xl tw-bg-brand-soft tw-p-4 tw-text-sm tw-text-[#444444]" aria-live="polite">
      <h3 className="tw-font-medium">{t('In plain words')}</h3>
      <p>{out.length ? t('Outside the range: {{n}} of {{total}} results.', { n: out.length, total: rows.length }) : t('None of these results is above or below its range.')}</p>
      {out.length > 0 && (
        <ul className="tw-space-y-1">{out.map(({ r, flag }) => {
          const about = LAB_TESTS.find((x) => x.key === r.key);
          return <li key={r.id}>• {nameOf(r)}{about && ` (${pick(about.aboutEn, about.aboutAr)})`}: {flag === 'high' ? t('above the range') : t('below the range')}</li>;
        })}</ul>
      )}
      <p className="tw-text-xs">{t('This only compares numbers with their ranges. It is not a diagnosis, so discuss your results with a doctor.')}</p>
    </div>
  );
}

export function LabResultsPage() {
  const { t, pick, lang } = useLang();
  const [mode, setMode] = useState<'upload' | 'manual'>('upload');
  const [file, setFile] = useState<File | null>(null);
  const [rows, setRows] = useState<Row[]>([]);
  const read = useMutation({
    mutationFn: (f: File) => analysisService.lab(f, lang),
    onSuccess: (found) => { if (found) setRows((old) => [...old, ...found.map((r) => ({ ...r, id: crypto.randomUUID() }))]); },
  });
  const nameOf = (r: Row) => { const x = LAB_TESTS.find((y) => y.key === r.key); return x ? pick(x.nameEn, x.nameAr) : r.name; };
  const tab = (on: boolean) => `tw-rounded-full tw-px-3 tw-py-2 tw-text-sm ${on ? 'tw-bg-brand tw-text-white' : ''}`;
  return (
    <LabToolPage badge="range" title={t('Lab Tests & Results')} lead={t('Upload your report for a doctor, or type the values to compare them with their ranges.')}>
      <Card cls="tw-space-y-5 tw-p-6">
        <div role="group" aria-label={t('How to add results')} className="tw-grid tw-grid-cols-2 tw-gap-1 tw-rounded-full tw-bg-brand-soft tw-p-1 tw-text-[#444444]">
          <button type="button" aria-pressed={mode === 'upload'} onClick={() => setMode('upload')} className={tab(mode === 'upload')}>{t('Upload a report')}</button>
          <button type="button" aria-pressed={mode === 'manual'} onClick={() => setMode('manual')} className={tab(mode === 'manual')}>{t('Type the values')}</button>
        </div>
        {mode === 'manual' ? <ManualEntry onAdd={(r) => setRows([...rows, r])} /> : (
          <>
            <FileDropzone label={t('Drop your lab report here, or click to choose it')} file={file} onChange={(f) => { setFile(f); read.reset(); }} />
            <Btn cls="tw-w-full" disabled={!file || read.isPending} onClick={() => file && read.mutate(file)}><ScanLine size={16} aria-hidden />{read.isPending ? t('Analyzing…') : t('Read the report')}</Btn>
            {read.isSuccess && read.data === null && <div role="status" className="tw-rounded-xl tw-bg-[#F2A93B]/25 tw-p-3 tw-text-sm">{t('Reading reports automatically is not connected yet. Type the values yourself, or send the file to a doctor.')}</div>}
            <ErrorNote error={read.error} />
            {file && <div className="tw-space-y-2 tw-border-t tw-pt-4"><h3 className="tw-font-medium">{t('Doctor’s review')}</h3><SendToDoctor key={`${file.name}${file.lastModified}`} file={file} kind="lab" /></div>}
          </>
        )}
      </Card>
      <Card cls="tw-space-y-4 tw-p-6">
        <h2 className="tw-text-lg tw-font-medium">{t('Your results')}</h2>
        {!rows.length ? <Muted>{t('No results yet. Add one to see it compared with its range.')}</Muted> : (
          <>
            <div className="tw-overflow-x-auto" tabIndex={0} role="region" aria-label={t('Your results')}>
              <table className="tw-w-full tw-text-sm">
                <thead><tr className="tw-text-xs tw-text-slate-500">{[t('Test'), t('Your result'), t('Range'), t('Status')].map((h) => <th key={h} scope="col" className="tw-p-2 !tw-text-start">{h}</th>)}<td /></tr></thead>
                <tbody>{rows.map((r) => (
                  <tr key={r.id} className="tw-border-t">
                    <th scope="row" className="tw-p-2 !tw-text-start tw-font-medium">{nameOf(r)}</th>
                    <td className="tw-whitespace-nowrap tw-p-2"><span dir="ltr">{r.value} {r.unit}</span></td>
                    <td className="tw-whitespace-nowrap tw-p-2 tw-text-slate-500"><span dir="ltr">{rangeText(r.low, r.high)}</span></td>
                    <td className="tw-whitespace-nowrap tw-p-2"><Flag flag={flagOf(r.value, r.low, r.high)} /></td>
                    <td className="tw-p-2 tw-text-end"><button type="button" aria-label={`${t('Remove')} ${nameOf(r)}`} onClick={() => setRows(rows.filter((x) => x.id !== r.id))} className="tw-text-[#E0575B]"><Trash2 size={16} aria-hidden /></button></td>
                  </tr>
                ))}</tbody>
              </table>
            </div>
            <Summary rows={rows} nameOf={nameOf} />
          </>
        )}
        <p className="tw-text-xs tw-text-slate-500">{t('Values you type stay on this page and are not saved.')}</p>
      </Card>
    </LabToolPage>
  );
}
