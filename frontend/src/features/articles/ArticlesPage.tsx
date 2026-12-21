import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { PenLine } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import type { Article } from '../../api';
import { useAuth } from '../../app/auth';
import { useNames, useSpecialties } from '../../components/catalogue';
import { Btn, Card, ErrorNote, Load, Muted, shrinkImage, useFilePicker } from '../../components/ui';
import { useLang } from '../../i18n';
import { articlesService } from '../../services/articlesService';

const INPUT = 'tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm';

function Editor({ article, onDone }: { article: Article | null; onDone: (saved: boolean) => void }) {
  const { t, lang, pick } = useLang();
  const specialties = useSpecialties().data?.filter((s) => s.aiEnabled || s.isBookable) ?? [];
  const [f, setF] = useState({ title: article ? pick(article.titleEn, article.titleAr) : '', body: article ? pick(article.bodyEn, article.bodyAr) : '', specialtyKey: article?.specialtyKey ?? '', cover: article?.cover });
  const [coverError, setCoverError] = useState<unknown>(null);
  const qc = useQueryClient();
  const save = useMutation({
    mutationFn: () => {
      const [title, body] = [f.title.trim(), f.body.trim()];
      const en = { titleEn: title, bodyEn: body };
      const ar = { titleAr: title, bodyAr: body };
      // A new article is shown as written in both languages. An edit changes only the language on screen.
      const old = article && { titleEn: article.titleEn, titleAr: article.titleAr, bodyEn: article.bodyEn, bodyAr: article.bodyAr };
      const texts = old ? { ...old, ...(lang === 'ar' ? ar : en) } : { ...en, ...ar };
      return articlesService.save({ ...texts, id: article?.id, specialtyKey: f.specialtyKey || null, cover: f.cover });
    },
    onSuccess: () => { void qc.invalidateQueries({ queryKey: ['articles'] }); onDone(true); },
  });
  const [picker, openPicker] = useFilePicker('image/jpeg,image/png,image/webp', ([file]) => {
    setCoverError(null);
    shrinkImage(file, 960).then((cover) => setF((x) => ({ ...x, cover })), () => setCoverError(new Error(t('This image could not be opened.'))));
  });
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  return (
    <form onSubmit={submit} className="tw-space-y-3">
      <h1 className="tw-font-medium">{article ? t('Edit Medical Article') : t('Publish Medical Article')}</h1>
      <input className={INPUT} dir="auto" aria-label={t('Title')} placeholder={t('Title')} value={f.title} onChange={(e) => setF({ ...f, title: e.target.value })} />
      <select className={INPUT} aria-label={t('Specialty')} value={f.specialtyKey} onChange={(e) => setF({ ...f, specialtyKey: e.target.value })}>{specialties.map((s) => <option key={s.key} value={s.key}>{pick(s.nameEn, s.nameAr)}</option>)}<option value="">{t('Preventive Care')}</option></select>
      {picker}
      <button type="button" onClick={openPicker} className="tw-flex tw-h-36 tw-w-full tw-items-center tw-justify-center tw-overflow-hidden tw-rounded-xl tw-border-2 tw-border-dashed tw-text-sm tw-text-slate-500">{f.cover ? <img src={f.cover} alt="" className="tw-h-full tw-w-full tw-object-cover" /> : t('Upload cover image')}</button>
      <textarea rows={6} className={INPUT} dir="auto" aria-label={t('Article content')} placeholder={t('Article content')} value={f.body} onChange={(e) => setF({ ...f, body: e.target.value })} />
      <ErrorNote error={coverError ?? save.error} />
      <div className="tw-flex tw-gap-2">
        <Btn type="submit" disabled={!f.title.trim() || !f.body.trim() || save.isPending}><PenLine size={16} aria-hidden />{article ? t('Save changes') : t('Publish article')}</Btn>
        {article && <Btn k="o" onClick={() => onDone(false)}>{t('Cancel')}</Btn>}
      </div>
    </form>
  );
}

export function ArticlesPage() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const q = useQuery({ queryKey: ['articles'], queryFn: articlesService.list });
  const [editing, setEditing] = useState<Article | null>(null);
  const [round, setRound] = useState(0);
  const [saved, setSaved] = useState(false);
  const qc = useQueryClient();
  const remove = useMutation({ mutationFn: articlesService.remove, onSuccess: () => qc.invalidateQueries({ queryKey: ['articles'] }) });
  const edit = (a: Article | null, justSaved = false) => { setEditing(a); setSaved(justSaved); setRound(round + 1); };
  const del = (a: Article) => {
    if (!window.confirm(t('Delete this article? This cannot be undone.'))) return;
    if (editing?.id === a.id) edit(null);
    remove.mutate(a.id);
  };
  return (
    <div className="tw-space-y-4">
      <Card cls="tw-mx-auto tw-max-w-2xl tw-space-y-3">
        <Editor key={round} article={editing} onDone={(ok) => edit(null, ok)} />
        {saved && <div role="status" className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-2 tw-text-sm">{t('Article saved successfully.')}</div>}
      </Card>
      <div className="tw-space-y-2">
        <div className="tw-font-medium">{t('Published articles')}</div>
        <ErrorNote error={remove.error} />
        <Load q={q}>
          {(all) => {
            const mine = all.filter((a) => a.authorId === user?.doctorId);
            return mine.length === 0 ? <Muted>{t('No articles yet.')}</Muted> : <>{mine.map((a) => (
              <Card key={a.id} cls="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3">
                <div className="tw-min-w-0"><div className="tw-font-medium">{pick(a.titleEn, a.titleAr)}</div><div className="tw-text-xs tw-text-slate-500">{a.specialtyKey ? names.specialty(a.specialtyKey) : t('Preventive Care')}</div></div>
                <div className="tw-flex tw-gap-2"><Btn k="ob" cls="!tw-px-3 !tw-py-1.5 tw-text-xs" onClick={() => { edit(a); window.scrollTo(0, 0); }}>{t('Edit')}</Btn><Btn k="d" cls="!tw-px-3 !tw-py-1.5 tw-text-xs" onClick={() => del(a)}>{t('Delete')}</Btn></div>
              </Card>
            ))}</>;
          }}
        </Load>
      </div>
    </div>
  );
}
