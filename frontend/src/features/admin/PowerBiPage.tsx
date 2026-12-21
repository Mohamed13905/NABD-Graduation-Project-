import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ChartColumn } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { Btn, ErrorNote, Load } from '../../components/ui';
import { useLang } from '../../i18n';
import { adminService } from '../../services/adminService';

/** Only Power BI's own pages are framed, whatever was saved. The server checks the same. */
const POWER_BI = 'https://app.powerbi.com/';

function PowerBi({ saved }: { saved: string }) {
  const { t } = useLang();
  const [url, setUrl] = useState(saved);
  const [full, setFull] = useState(false);
  const [round, setRound] = useState(0);
  const qc = useQueryClient();
  const save = useMutation({ mutationFn: () => adminService.setPowerBi(url.trim()), onSuccess: () => qc.invalidateQueries({ queryKey: ['powerbi'] }) });
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  return (
    <div className={`${full ? 'tw-fixed tw-inset-0 tw-z-50 tw-overflow-auto tw-bg-[#F8FAFC] tw-p-4 md:tw-p-8 ' : ''}tw-rounded-2xl tw-border tw-border-[#333333]/10 tw-bg-white tw-p-4 tw-shadow-sm`}>
      <div className="tw-mb-4 tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3">
        <div><h1 className="tw-text-lg tw-font-medium">{t('Advanced Analytics')}</h1><p className="tw-text-xs tw-text-slate-500">{t('Power BI Embedded dashboard')}</p></div>
        <div className="tw-flex tw-flex-wrap tw-items-center tw-gap-2">
          <span className="tw-rounded-full tw-bg-[#2FB67C]/15 tw-px-3 tw-py-1 tw-text-xs tw-text-[#166534]">{saved ? t('Embed URL configured') : t('Waiting for embed URL')}</span>
          <Btn k="ob" cls="!tw-px-3 !tw-py-2 tw-text-xs" aria-pressed={full} onClick={() => setFull(!full)}>{t('Fullscreen')}</Btn>
          <Btn k="o" cls="!tw-px-3 !tw-py-2 tw-text-xs" onClick={() => setRound(round + 1)}>{t('Refresh data')}</Btn>
        </div>
      </div>
      <form onSubmit={submit} className="tw-mb-4 tw-flex tw-flex-wrap tw-gap-2"><input value={url} onChange={(e) => setUrl(e.target.value)} aria-label="Paste Power BI embed URL (demo)" placeholder="Paste Power BI embed URL (demo)" className="tw-min-w-0 tw-flex-1 tw-rounded-xl tw-border tw-p-2.5 tw-text-sm" /><Btn type="submit" disabled={save.isPending}>{t('Load preview')}</Btn></form>
      <ErrorNote error={save.error} />
      {saved.startsWith(POWER_BI)
        ? <div key={round} className="tw-overflow-hidden tw-rounded-xl tw-border tw-bg-[#F8FAFC]"><iframe title="NABD Power BI Analytics" src={saved} width="100%" height="800" allowFullScreen referrerPolicy="no-referrer" className="tw-w-full" /></div>
        : <div className="tw-flex tw-min-h-[360px] tw-flex-col tw-items-center tw-justify-center tw-rounded-2xl tw-border-2 tw-border-dashed tw-bg-[#F8FAFC] tw-p-8 tw-text-center"><ChartColumn size={48} aria-hidden /><div className="tw-mt-3 tw-font-medium">{t('Analytics dashboard is not configured yet')}</div><p className="tw-mt-2 tw-max-w-md tw-text-sm tw-text-slate-500">{t('Set POWER_BI_EMBED_URL in this view or paste a temporary embed URL above to preview the dashboard.')}</p></div>}
    </div>
  );
}

export function PowerBiPage() {
  const q = useQuery({ queryKey: ['powerbi'], queryFn: adminService.powerBi });
  return <Load q={q}>{(saved) => <PowerBi saved={saved} />}</Load>;
}
