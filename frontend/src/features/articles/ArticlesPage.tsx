import { useMutation, useQuery } from '@tanstack/react-query';
import { useState, type FormEvent } from 'react';
import { api, type Article } from '../../api';
import { useAuth } from '../../app/auth';
import { useNames, useSpecialties } from '../../components/catalogue';
import { Card, ConfirmButton, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';

type Draft = Omit<Article, 'id' | 'authorId' | 'createdAt'> & { id?: string };
const BLANK: Draft = { titleAr: '', titleEn: '', bodyAr: '', bodyEn: '', specialtyKey: null };

function Editor({ start, onDone }: { start: Draft; onDone: () => void }) {
  const { t, pick } = useLang();
  const specialties = useSpecialties();
  const [d, setD] = useState(start);
  // An article written in one language is shown as is in the other.
  const save = useMutation({
    mutationFn: () => api.saveArticle({ ...d, titleAr: d.titleAr || d.titleEn, titleEn: d.titleEn || d.titleAr, bodyAr: d.bodyAr || d.bodyEn, bodyEn: d.bodyEn || d.bodyAr }),
    onSuccess: () => { toast(t('Article saved')); onDone(); },
  });
  const ok = (d.titleAr.trim() && d.bodyAr.trim()) || (d.titleEn.trim() && d.bodyEn.trim());
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  return (
    <form onSubmit={submit}>
      <div className="row g-3">
        <div className="col-md-6"><label className="form-label" htmlFor="a-tar">{t('Title in Arabic')}</label><input id="a-tar" className="form-control" dir="rtl" value={d.titleAr} onChange={(e) => setD({ ...d, titleAr: e.target.value })} /></div>
        <div className="col-md-6"><label className="form-label" htmlFor="a-ten">{t('Title in English')}</label><input id="a-ten" className="form-control" dir="ltr" value={d.titleEn} onChange={(e) => setD({ ...d, titleEn: e.target.value })} /></div>
        <div className="col-md-6"><label className="form-label" htmlFor="a-bar">{t('Text in Arabic')}</label><textarea id="a-bar" rows={6} className="form-control" dir="rtl" value={d.bodyAr} onChange={(e) => setD({ ...d, bodyAr: e.target.value })} /></div>
        <div className="col-md-6"><label className="form-label" htmlFor="a-ben">{t('Text in English')}</label><textarea id="a-ben" rows={6} className="form-control" dir="ltr" value={d.bodyEn} onChange={(e) => setD({ ...d, bodyEn: e.target.value })} /></div>
        <div className="col-md-6">
          <label className="form-label" htmlFor="a-sp">{t('Specialty')}</label>
          <select id="a-sp" className="form-select" value={d.specialtyKey ?? ''} onChange={(e) => setD({ ...d, specialtyKey: e.target.value || null })}><option value="">{t('Preventive care')}</option>{specialties.data?.map((s) => <option key={s.key} value={s.key}>{pick(s.nameEn, s.nameAr)}</option>)}</select>
        </div>
      </div>
      <p className="small text-body-secondary mt-2">{t('Fill in at least one language.')}</p>
      <ErrorNote error={save.error} />
      <button className="btn btn-primary" disabled={!ok || save.isPending}>{d.id ? t('Save changes') : t('Publish article')}</button>
      {d.id && <button type="button" className="btn btn-link" onClick={onDone}>{t('Go back')}</button>}
    </form>
  );
}

export function ArticlesPage() {
  const { t, pick, date } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const q = useQuery({ queryKey: ['articles'], queryFn: api.articles });
  const [editing, setEditing] = useState<Draft>(BLANK);
  const [round, setRound] = useState(0);
  const remove = useMutation({ mutationFn: api.deleteArticle });
  const edit = (d: Draft) => { setEditing(d); setRound(round + 1); };
  return (
    <>
      <PageTitle>{t('Articles')}</PageTitle>
      <div className="d-flex flex-column gap-4">
        <Card title={editing.id ? t('Edit article') : t('New article')}><Editor key={round} start={editing} onDone={() => edit(BLANK)} /></Card>
        <Card title={t('My articles')}>
          <ErrorNote error={remove.error} />
          <Load q={q}>
            {(all) => {
              const mine = all.filter((a) => a.authorId === user?.doctorId);
              return mine.length ? (
                <ul className="list-group list-group-flush">
                  {mine.map((a) => (
                    <li key={a.id} className="list-group-item bg-transparent px-0 d-flex flex-wrap align-items-center gap-2">
                      <span className="flex-grow-1"><strong>{pick(a.titleEn, a.titleAr)}</strong><small className="d-block text-body-secondary">{a.specialtyKey ? names.specialty(a.specialtyKey) : t('Preventive care')} · {date(a.createdAt)}</small></span>
                      <button type="button" className="btn btn-sm btn-outline-primary" onClick={() => { edit(a); window.scrollTo(0, 0); }}>{t('Edit')}</button>
                      <ConfirmButton label={t('Delete')} question={t('Delete this article? This cannot be undone.')} onConfirm={() => { if (editing.id === a.id) edit(BLANK); remove.mutate(a.id); }} />
                    </li>
                  ))}
                </ul>
              ) : <Empty>{t('No articles yet.')}</Empty>;
            }}
          </Load>
        </Card>
      </div>
    </>
  );
}
