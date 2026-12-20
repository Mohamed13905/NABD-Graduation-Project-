import i18n from 'i18next';
import { initReactI18next, useTranslation } from 'react-i18next';
import type { Lang } from '../api/types';
import { ar } from './ar';

// English text is the key. A test fails if any key used in the app has no Arabic.
void i18n.use(initReactI18next).init({
  lng: 'ar',
  fallbackLng: false,
  resources: { ar: { translation: ar }, en: { translation: {} } },
  keySeparator: false,
  nsSeparator: false,
  interpolation: { escapeValue: false },
  initAsync: false,
});

export default i18n;

/** Marks a label for translation where t() is not available yet. */
export const tk = (key: string) => key;

const LOCALE = { ar: 'ar-EG-u-nu-latn', en: 'en-GB' } as const;

export function useLang() {
  const { t: raw, i18n: inst } = useTranslation();
  const lang = inst.language as Lang;
  const locale = LOCALE[lang];
  const toDate = (v: string) => new Date(v.length === 10 ? `${v}T00:00` : v);
  const wide = lang === 'ar' ? 'long' : 'short';
  const dayMonth = (v: string) => `${toDate(v).getDate()} ${toDate(v).toLocaleDateString(locale, { month: wide })}`;
  return {
    lang,
    t: (key: string, vars?: Record<string, string | number>): string => raw(key, vars ?? {}),
    /** Picks the language version of a field such as nameEn / nameAr. */
    pick: (en: string, arabic: string) => (lang === 'ar' ? arabic : en),
    /** "Wed 2 Dec" or "الأربعاء 2 ديسمبر". */
    day: (v: string) => `${toDate(v).toLocaleDateString(locale, { weekday: wide })} ${dayMonth(v)}`,
    dayMonth,
    date: (v: string) => `${dayMonth(v)} ${toDate(v).getFullYear()}`,
    /** 24-hour clock, as in "09:30". */
    time: (v: string) => toDate(v).toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' }),
    weekdays: (days: number[]) => {
      const name = (n: number) => new Date(2023, 0, 1 + n).toLocaleDateString(locale, { weekday: wide });
      if (days.length > 4) return `${name(days[0])}–${name(days[days.length - 1])}`;
      return days.map(name).join(lang === 'ar' ? ' و' : ', ');
    },
    money: (n: number) => `${n.toLocaleString('en-US')} ${lang === 'ar' ? 'ج.م' : 'EGP'}`,
  };
}
