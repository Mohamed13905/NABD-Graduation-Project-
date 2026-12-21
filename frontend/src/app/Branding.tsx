import { useEffect } from 'react';
import { useClinic } from '../components/catalogue';
import { useLang } from '../i18n';
import { usePrefs } from './prefs';

const channels = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
/** Mixes a colour with white (amount above 0) or black (below 0). */
const mix = (rgb: number[], amount: number) => rgb.map((c) => Math.round(amount > 0 ? c + (255 - c) * amount : c * (1 + amount)));
const css = (rgb: number[]) => rgb.join(' ');

/** The CSS variables behind the brand- colours. The defaults in app.css are the original NABD colours. */
export function brandVariables(primary: string, secondary: string): Record<string, string> {
  const [p, s] = [channels(primary), channels(secondary)];
  return {
    '--nabd-primary': css(p),
    '--nabd-primary-deep': css(mix(p, -0.15)),
    '--nabd-primary-dark': css(mix(p, -0.38)),
    '--nabd-secondary': css(s),
    '--nabd-soft': css(mix(s, 0.67)),
  };
}

/** Applies the clinic's colours, name and default language and theme. Renders nothing. */
export function ClinicBranding() {
  const clinic = useClinic().data;
  const { pick } = useLang();
  const { applyDefaults } = usePrefs();
  useEffect(() => {
    if (!clinic) return;
    const root = document.documentElement.style;
    Object.entries(brandVariables(clinic.primaryColor, clinic.secondaryColor)).forEach(([k, v]) => root.setProperty(k, v));
  }, [clinic]);
  useEffect(() => { if (clinic) applyDefaults(clinic.language, clinic.theme); }, [clinic, applyDefaults]);
  const name = clinic && pick(clinic.nameEn, clinic.nameAr);
  useEffect(() => { if (name) document.title = name; }, [name]);
  return null;
}
