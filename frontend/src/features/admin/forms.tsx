import { useQueryClient } from '@tanstack/react-query';
import type { ReactNode } from 'react';
import { useLang } from '../../i18n';

export const INPUT = 'tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm';

/** A labelled control. The label is shown above it. */
export function Field({ label, children }: { label: string; children: ReactNode }) {
  return <label className="tw-block tw-space-y-1 tw-text-xs tw-text-slate-500"><span className="tw-block">{label}</span>{children}</label>;
}

/** An English and an Arabic version of one text. One of the two is enough. */
export function TextPair({ label, en, ar, onChange, rows }: { label: string; en: string; ar: string; onChange: (en: string, ar: string) => void; rows?: number }) {
  const { t } = useLang();
  const box = (value: string, set: (v: string) => void, dir: 'ltr' | 'rtl', name: string) => (rows
    ? <textarea rows={rows} dir={dir} aria-label={name} value={value} onChange={(e) => set(e.target.value)} className={INPUT} />
    : <input dir={dir} aria-label={name} value={value} onChange={(e) => set(e.target.value)} className={INPUT} />);
  return (
    <div className="tw-grid tw-gap-2 md:tw-grid-cols-2">
      <Field label={`${label} (${t('Arabic')})`}>{box(ar, (v) => onChange(en, v), 'rtl', `${label} (${t('Arabic')})`)}</Field>
      <Field label={`${label} (${t('English')})`}>{box(en, (v) => onChange(v, ar), 'ltr', `${label} (${t('English')})`)}</Field>
    </div>
  );
}

/** A labelled switch as a checkbox, for forms. */
export function Check({ label, checked, onChange }: { label: string; checked: boolean; onChange: (v: boolean) => void }) {
  return <label className="tw-inline-flex tw-items-center tw-gap-2 tw-text-sm"><input type="checkbox" className="form-check-input tw-m-0" checked={checked} onChange={(e) => onChange(e.target.checked)} />{label}</label>;
}

/** After an admin change, everything that shows clinic data loads again. */
export function useCatalogueRefresh() {
  const qc = useQueryClient();
  return () => Promise.all(['clinic', 'specialties', 'doctors', 'branches', 'admin-specialties', 'admin-branches', 'admin-doctors'].map((k) => qc.invalidateQueries({ queryKey: [k] })));
}

/** A weekday name. 4 January 2026 was a Sunday. */
export const dayName = (day: number, lang: string) => new Date(2026, 0, 4 + day).toLocaleDateString(lang === 'ar' ? 'ar-EG' : 'en-US', { weekday: 'long' });
