import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import ltrCss from 'bootstrap/dist/css/bootstrap.min.css?url';
import rtlCss from 'bootstrap/dist/css/bootstrap.rtl.min.css?url';
import type { Lang } from '../api/types';
import i18n from '../i18n';

type Theme = 'light' | 'dark';
interface Prefs {
  lang: Lang;
  theme: Theme;
  setLang: (l: Lang) => void;
  setTheme: (t: Theme) => void;
  /** The clinic's own defaults. They apply only until the visitor makes a choice of their own. */
  applyDefaults: (l: Lang, t: Theme) => void;
}
const Ctx = createContext<Prefs | null>(null);

const saved = <T extends string>(key: string, allowed: T[], fallback: T): T => {
  try {
    const v = localStorage.getItem(key) as T;
    return allowed.includes(v) ? v : fallback;
  } catch {
    return fallback;
  }
};
const chosen = (key: string) => {
  try {
    return localStorage.getItem(key) !== null;
  } catch {
    return false;
  }
};
const remember = (key: string, value: string) => {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* the choice lasts for this visit only */
  }
};

/** Bootstrap ships separate LTR and RTL builds. This loads the right one ahead of the app's own styles. */
function useBootstrapCss(lang: Lang): boolean {
  const [ready, setReady] = useState(false);
  useEffect(() => {
    const href = lang === 'ar' ? rtlCss : ltrCss;
    const old = document.getElementById('bootstrap-css');
    const link = document.createElement('link');
    link.rel = 'stylesheet';
    link.href = href;
    const done = () => {
      old?.remove();
      link.id = 'bootstrap-css';
      document.documentElement.lang = lang;
      document.documentElement.dir = lang === 'ar' ? 'rtl' : 'ltr';
      setReady(true);
    };
    link.onload = done;
    link.onerror = done;
    document.head.prepend(link);
    return () => {
      link.onload = null;
      link.onerror = null;
      if (!link.id) link.remove();
    };
  }, [lang]);
  return ready;
}

export function PrefsProvider({ children }: { children: ReactNode }) {
  const [lang, setLangState] = useState<Lang>(() => saved('nabd.lang', ['ar', 'en'], 'ar'));
  const [theme, setThemeState] = useState<Theme>(() => saved('nabd.theme', ['light', 'dark'], 'light'));
  const ready = useBootstrapCss(lang);

  useEffect(() => void i18n.changeLanguage(lang), [lang]);
  useEffect(() => {
    document.documentElement.dataset.bsTheme = theme;
    document.body.classList.toggle('nabd-dark', theme === 'dark');
  }, [theme]);

  const value = useMemo<Prefs>(
    () => ({
      lang,
      theme,
      setLang: (l) => { setLangState(l); remember('nabd.lang', l); },
      setTheme: (t) => { setThemeState(t); remember('nabd.theme', t); },
      applyDefaults: (l, t) => {
        if (!chosen('nabd.lang')) setLangState(l);
        if (!chosen('nabd.theme')) setThemeState(t);
      },
    }),
    [lang, theme],
  );
  return <Ctx.Provider value={value}>{ready ? children : null}</Ctx.Provider>;
}

export function usePrefs(): Prefs {
  const v = useContext(Ctx);
  if (!v) throw new Error('usePrefs needs PrefsProvider');
  return v;
}
