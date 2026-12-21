import { useMutation, useQueryClient } from '@tanstack/react-query';
import { HeartPulse, Palette } from 'lucide-react';
import { useState, type CSSProperties, type FormEvent } from 'react';
import type { ClinicSettings } from '../../api';
import { brandVariables } from '../../app/Branding';
import { useClinic } from '../../components/catalogue';
import { Btn, Card, ErrorNote, Load } from '../../components/ui';
import { useLang } from '../../i18n';
import { adminService } from '../../services/adminService';
import { Field, INPUT, TextPair } from './forms';

const NABD_COLOURS = { primaryColor: '#0B8FAC', secondaryColor: '#7BC1B7' };
const isColour = (v: string) => /^#[0-9a-f]{6}$/i.test(v);

function Colour({ label, value, onChange }: { label: string; value: string; onChange: (v: string) => void }) {
  return (
    <Field label={label}>
      <span className="tw-flex tw-items-center tw-gap-2">
        <input type="color" aria-label={label} value={isColour(value) ? value : '#000000'} onChange={(e) => onChange(e.target.value.toUpperCase())} className="tw-h-10 tw-w-12 tw-cursor-pointer tw-rounded-lg tw-border tw-p-1" />
        <input dir="ltr" aria-label={`${label} (hex)`} value={value} onChange={(e) => onChange(e.target.value)} className={`${INPUT} tw-font-mono`} />
      </span>
    </Field>
  );
}

/** The clinic's name, contact details and look. Saved settings apply to every page at once. */
function Branding({ saved }: { saved: ClinicSettings }) {
  const { t, pick } = useLang();
  const qc = useQueryClient();
  const [f, setF] = useState<ClinicSettings>(saved);
  const [done, setDone] = useState(false);
  const save = useMutation({
    mutationFn: () => adminService.saveClinic(f),
    onSuccess: (c) => { qc.setQueryData(['clinic'], c); setF(c); setDone(true); },
  });
  const set = (changes: Partial<ClinicSettings>) => { setF({ ...f, ...changes }); setDone(false); };
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  // The preview uses the colours being edited, before they are saved.
  const preview = (isColour(f.primaryColor) && isColour(f.secondaryColor) ? brandVariables(f.primaryColor, f.secondaryColor) : {}) as CSSProperties;
  return (
    <Card>
      <form onSubmit={submit} className="tw-space-y-3">
        <div className="tw-flex tw-items-center tw-gap-2 tw-font-medium"><Palette size={18} aria-hidden />{t('Clinic identity')}</div>
        <TextPair label={t('Clinic name')} en={f.nameEn} ar={f.nameAr} onChange={(nameEn, nameAr) => set({ nameEn, nameAr })} />
        <div className="tw-grid tw-gap-2 md:tw-grid-cols-2">
          <Field label={t('Contact email')}><input type="email" dir="ltr" value={f.contactEmail} onChange={(e) => set({ contactEmail: e.target.value })} className={INPUT} /></Field>
          <Field label={t('Contact phone')}><input type="tel" dir="ltr" value={f.contactPhone} onChange={(e) => set({ contactPhone: e.target.value })} className={INPUT} /></Field>
        </div>
        <Field label={t('Logo link (https)')}><input type="url" dir="ltr" placeholder="https://" value={f.logoUrl ?? ''} onChange={(e) => set({ logoUrl: e.target.value })} className={INPUT} /></Field>
        <div className="tw-grid tw-gap-2 md:tw-grid-cols-2">
          <Colour label={t('Main colour')} value={f.primaryColor} onChange={(primaryColor) => set({ primaryColor })} />
          <Colour label={t('Second colour')} value={f.secondaryColor} onChange={(secondaryColor) => set({ secondaryColor })} />
        </div>
        <div className="tw-grid tw-gap-2 md:tw-grid-cols-2">
          <Field label={t('Default language')}><select value={f.language} onChange={(e) => set({ language: e.target.value as ClinicSettings['language'] })} className={INPUT}><option value="ar">العربية</option><option value="en">English</option></select></Field>
          <Field label={t('Default theme')}><select value={f.theme} onChange={(e) => set({ theme: e.target.value as ClinicSettings['theme'] })} className={INPUT}><option value="light">{t('Light')}</option><option value="dark">{t('Dark')}</option></select></Field>
        </div>
        <div style={preview} aria-label={t('Preview')} className="tw-flex tw-flex-wrap tw-items-center tw-gap-3 tw-rounded-xl tw-border tw-bg-brand-soft tw-p-3">
          <span className="tw-flex tw-h-10 tw-w-10 tw-items-center tw-justify-center tw-overflow-hidden tw-rounded-full tw-bg-brand tw-text-white">{f.logoUrl?.startsWith('https://') ? <img src={f.logoUrl} alt="" referrerPolicy="no-referrer" className="tw-h-full tw-w-full tw-bg-white tw-object-cover" /> : <HeartPulse size={22} aria-hidden />}</span>
          <span className="tw-text-lg tw-font-medium tw-text-brand">{pick(f.nameEn || f.nameAr, f.nameAr || f.nameEn)}</span>
          <span className="tw-rounded-full tw-bg-brand tw-px-4 tw-py-1.5 tw-text-sm tw-text-white">{t('Book Appointment')}</span>
          <span className="tw-rounded-full tw-border tw-border-brand2 tw-bg-white tw-px-4 tw-py-1.5 tw-text-sm tw-text-brand">{t('Preview')}</span>
        </div>
        <ErrorNote error={save.error} />
        {done && <div role="status" className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-2 tw-text-sm">{t('Clinic settings saved. Every page now uses them.')}</div>}
        <div className="tw-flex tw-flex-wrap tw-gap-2">
          <Btn type="submit" disabled={save.isPending}>{t('Save changes')}</Btn>
          <Btn k="o" onClick={() => set(NABD_COLOURS)}>{t('Use the NABD colours')}</Btn>
        </div>
      </form>
    </Card>
  );
}

export function BrandingForm() {
  return <Load q={useClinic()}>{(c) => <Branding saved={c} />}</Load>;
}
