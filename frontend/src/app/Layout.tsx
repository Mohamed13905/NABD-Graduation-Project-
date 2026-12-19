import { useQuery } from '@tanstack/react-query';
import { CalendarDays, HeartPulse, LogOut, Menu, Moon, ShieldPlus, Sun, UserRound } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { api } from '../api';
import { useLang } from '../i18n';
import { homeFor, useAuth } from './auth';
import { DemoBar } from './DemoBar';
import { ErrorBoundary } from './ErrorBoundary';
import { usePrefs } from './prefs';

export function Brand() {
  const { t } = useLang();
  return (
    <span className="d-inline-flex align-items-center gap-2 fw-bold fs-5">
      <span className="nabd-icon nabd-logo"><HeartPulse size={22} aria-hidden /></span>{t('NABD')}
    </span>
  );
}

export function PrefButtons() {
  const { t } = useLang();
  const { lang, theme, setLang, setTheme } = usePrefs();
  return (
    <>
      <button type="button" className="btn btn-sm btn-outline-secondary" lang={lang === 'ar' ? 'en' : 'ar'} onClick={() => setLang(lang === 'ar' ? 'en' : 'ar')}>
        {lang === 'ar' ? 'English' : 'العربية'}
      </button>
      <button type="button" className="btn btn-sm btn-outline-secondary" aria-label={theme === 'dark' ? t('Use light mode') : t('Use dark mode')} onClick={() => setTheme(theme === 'dark' ? 'light' : 'dark')}>
        {theme === 'dark' ? <Sun size={18} /> : <Moon size={18} />}
      </button>
    </>
  );
}

function UserMenu() {
  const { t, pick } = useLang();
  const { user, logout } = useAuth();
  const navigate = useNavigate();
  const [open, setOpen] = useState(false);
  const loc = useLocation();
  useEffect(() => setOpen(false), [loc]);
  if (!user) return <Link className="btn btn-sm btn-outline-primary" to="/login">{t('Sign in')}</Link>;
  return (
    <div className="dropdown" onBlur={(e) => !e.currentTarget.contains(e.relatedTarget) && setOpen(false)} onKeyDown={(e) => e.key === 'Escape' && setOpen(false)}>
      <button type="button" className="btn btn-sm btn-outline-secondary dropdown-toggle" aria-expanded={open} onClick={() => setOpen(!open)}>{pick(user.nameEn, user.nameAr)}</button>
      <ul className={`dropdown-menu dropdown-menu-end ${open ? 'show' : ''}`} style={{ insetInlineEnd: 0 }}>
        {user.role === 'Patient' && (
          <>
            <li><Link className="dropdown-item" to="/profile"><UserRound size={16} className="me-2" aria-hidden />{t('My profile')}</Link></li>
            <li><Link className="dropdown-item" to="/appointments"><CalendarDays size={16} className="me-2" aria-hidden />{t('My appointments')}</Link></li>
            <li><Link className="dropdown-item" to="/insurance"><ShieldPlus size={16} className="me-2" aria-hidden />{t('My insurance')}</Link></li>
          </>
        )}
        <li><button type="button" className="dropdown-item" onClick={() => void logout().then(() => navigate('/'))}><LogOut size={16} className="me-2" aria-hidden />{t('Sign out')}</button></li>
      </ul>
    </div>
  );
}

function PatientNav() {
  const { t } = useLang();
  const physio = useQuery({ queryKey: ['physio-access'], queryFn: api.hasPhysioAccess });
  const links: [string, string][] = [
    ['/', t('Home')],
    ['/appointments', t('My appointments')],
    ['/queue', t('Live queue')],
    ['/records', t('Records & prescriptions')],
    ['/messages', t('Doctor messages')],
    ['/triage', t('AI triage')],
  ];
  if (physio.data) links.push(['/physio', t('Physical therapy')]);
  return (
    <ul className="navbar-nav flex-wrap">
      {links.map(([to, label]) => <li key={to} className="nav-item"><NavLink className="nav-link" to={to} end={to === '/'}>{label}</NavLink></li>)}
    </ul>
  );
}

export function Layout() {
  const { t } = useLang();
  const { user } = useAuth();
  const [open, setOpen] = useState(false);
  const loc = useLocation();
  useEffect(() => { setOpen(false); window.scrollTo(0, 0); }, [loc.pathname]);
  return (
    <div className="d-flex flex-column min-vh-100">
      <a className="visually-hidden-focusable p-2" href="#main">{t('Skip to content')}</a>
      <DemoBar />
      <header className="nabd-header sticky-top">
        <nav className="navbar navbar-expand-xl py-2" aria-label={t('Main menu')}>
          <div className="container-xl gap-2">
            <Link className="text-decoration-none" to={homeFor(user?.role)}><Brand /></Link>
            <div className="d-flex align-items-center gap-2 order-xl-last ms-auto">
              <PrefButtons />
              <UserMenu />
              {user?.role === 'Patient' && (
                <button type="button" className="btn btn-sm btn-outline-secondary d-xl-none" aria-expanded={open} aria-label={t('Main menu')} onClick={() => setOpen(!open)}><Menu size={18} /></button>
              )}
            </div>
            {user?.role === 'Patient' && <div className={`navbar-collapse collapse ${open ? 'show' : ''}`}><PatientNav /></div>}
          </div>
        </nav>
      </header>
      <main id="main" className="flex-grow-1"><ErrorBoundary key={loc.pathname}><Outlet /></ErrorBoundary></main>
    </div>
  );
}
