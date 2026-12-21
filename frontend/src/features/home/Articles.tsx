import { useQuery } from '@tanstack/react-query';
import { Newspaper, UserRound, X } from 'lucide-react';
import { useState } from 'react';
import type { Article } from '../../api';
import { useDoctors, useNames } from '../../components/catalogue';
import { gradient } from '../../components/demoContent';
import { Load, Overlay, Page } from '../../components/ui';
import { useLang } from '../../i18n';
import { articlesService } from '../../services/articlesService';

/** Cover picture, or the original coloured panel when there is none. */
export function Cover({ a, height, icon }: { a: Article; height: string; icon: number }) {
  const author = useDoctors().data?.findIndex((d) => d.id === a.authorId) ?? 0;
  return (
    <div className={`tw-flex tw-items-center tw-justify-center tw-bg-gradient-to-br tw-text-white/80 ${height} ${gradient(author)}`}>
      {a.cover ? <img src={a.cover} alt="" className="tw-absolute tw-inset-0 tw-h-full tw-w-full tw-object-cover" /> : <Newspaper size={icon} strokeWidth={1.3} aria-hidden />}
    </div>
  );
}

function ArticleView({ a, label, onClose }: { a: Article; label: string; onClose: () => void }) {
  const { t, pick, date } = useLang();
  const author = useDoctors().data?.find((d) => d.id === a.authorId);
  const title = pick(a.titleEn, a.titleAr);
  return (
    <Overlay label={title} onClose={onClose} className="tw-z-50 tw-items-start tw-overflow-y-auto tw-bg-black/50 tw-p-4">
      <article className="tw-my-8 tw-w-full tw-max-w-2xl tw-overflow-hidden tw-rounded-2xl tw-bg-white">
        <div className="tw-relative">
          <Cover a={a} height="tw-h-56" icon={72} />
          <button type="button" aria-label={t('Close')} onClick={onClose} className="tw-absolute tw-end-3 tw-top-3 tw-rounded-full tw-bg-black/40 tw-p-2 tw-text-white"><X size={18} /></button>
        </div>
        <div className="tw-space-y-3 tw-p-6">
          <span className="tw-rounded-full tw-bg-[#7BC1B7] tw-px-3 tw-py-0.5 tw-text-xs tw-text-[#333333]">{label}</span>
          <h2 className="tw-text-2xl tw-font-medium tw-text-[#444444]">{title}</h2>
          <div className="tw-flex tw-items-center tw-gap-2 tw-text-sm tw-text-slate-500"><UserRound size={16} aria-hidden />{author && `${pick(author.nameEn, author.nameAr)} · ${pick(author.titleEn, author.titleAr)} · `}{date(a.createdAt)}</div>
          {pick(a.bodyEn, a.bodyAr).split(/\n{2,}/).map((p, i) => <p key={i} dir="auto" className="prewrap tw-leading-8">{p}</p>)}
        </div>
      </article>
    </Overlay>
  );
}

function Articles() {
  const { t, pick } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['articles'], queryFn: articlesService.list });
  const [filter, setFilter] = useState<string | null | 'all'>('all');
  const [open, setOpen] = useState<Article | null>(null);
  const label = (key: string | null) => (key ? names.specialty(key) : t('Preventive care'));
  return (
    <Load q={q}>
      {(all) => (
        <>
          <div className="tw-mb-6 tw-flex tw-flex-wrap tw-justify-center tw-gap-2">
            {['all' as const, ...new Set(all.map((a) => a.specialtyKey))].map((k) => (
              <button key={k ?? 'general'} type="button" aria-pressed={filter === k} onClick={() => setFilter(k)} className={`tw-rounded-full tw-border tw-px-4 tw-py-1.5 tw-text-sm ${filter === k ? 'tw-border-[#0B8FAC] tw-bg-[#0B8FAC] tw-text-white' : ''}`}>{k === 'all' ? t('All') : label(k)}</button>
            ))}
          </div>
          <div className="tw-grid tw-gap-6 md:tw-grid-cols-3">
            {all.filter((a) => filter === 'all' || a.specialtyKey === filter).slice(0, 6).map((a) => (
              <button key={a.id} type="button" onClick={() => setOpen(a)} className="tw-overflow-hidden tw-rounded-2xl tw-border tw-border-transparent tw-bg-white tw-text-start tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-[#7BC1B7] hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)]">
                <div className="tw-relative">
                  <Cover a={a} height="tw-h-44" icon={56} />
                  <span className="tw-absolute tw-end-3 tw-top-3 tw-rounded-full tw-bg-[#7BC1B7] tw-px-3 tw-py-0.5 tw-text-xs tw-text-[#333333]">{label(a.specialtyKey)}</span>
                </div>
                <div className="tw-space-y-2 tw-p-5">
                  <div className="tw-font-medium tw-text-[#444444]">{pick(a.titleEn, a.titleAr)}</div>
                  <p className="tw-text-sm tw-leading-6 tw-text-slate-500">{pick(a.excerptEn ?? a.bodyEn, a.excerptAr ?? a.bodyAr).slice(0, 110)}</p>
                  <div className="tw-pt-1 tw-text-xs tw-text-slate-400">{names.doctor(a.authorId)}</div>
                </div>
              </button>
            ))}
          </div>
          {open && <ArticleView a={open} label={label(open.specialtyKey)} onClose={() => setOpen(null)} />}
        </>
      )}
    </Load>
  );
}

/** Doctors' articles. Not linked from the top bar or home page, but the address keeps working. */
export function ArticlesListPage() {
  const { t } = useLang();
  return <Page name={t('Medical Blog')}><Articles /></Page>;
}
