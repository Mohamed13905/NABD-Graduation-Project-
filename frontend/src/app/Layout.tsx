import { useQuery } from '@tanstack/react-query';
import { CalendarDays, ChevronDown, Facebook, HeartPulse, Instagram, Linkedin, LogOut, Mail, MapPin, Moon, ShieldPlus, Sun, Twitter, UserRound } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { api } from '../api';
import { useBranches } from '../components/catalogue';
import { Btn, btn } from '../components/ui';
import { useLang } from '../i18n';
import { homeFor, useAuth } from './auth';
import { DemoBar } from './DemoBar';
import { ErrorBoundary } from './ErrorBoundary';
import { usePrefs } from './prefs';
import { useBook } from './useBook';

const SOCIAL = { Facebook, Twitter, Linkedin, Instagram };

function ContactStrip() {
  const { pick } = useLang();
  const main = useBranches().data?.[0];
  return (
    <div className="tw-hidden tw-bg-[#F5F5F5] tw-px-4 tw-py-2 tw-text-xs tw-text-slate-500 md:tw-block">
      <div className="tw-mx-auto tw-flex tw-max-w-6xl tw-items-center tw-justify-between tw-px-3">
        <div className="tw-flex tw-gap-6">
          <span className="tw-flex tw-items-center tw-gap-2"><span className="tw-text-[#0B8FAC]"><MapPin size={14} aria-hidden /></span>{main && pick(main.addressEn, main.addressAr)}</span>
          <span className="tw-flex tw-items-center tw-gap-2"><span className="tw-text-[#0B8FAC]"><Mail size={14} aria-hidden /></span>hello@nabd.health</span>
        </div>
        <div className="tw-flex tw-gap-3">{Object.entries(SOCIAL).map(([name, Icon]) => <a key={name} href="#" onClick={(e) => e.preventDefault()} aria-label={`NABD ${name}`} className="hover:tw-text-[#0B8FAC]"><Icon size={14} aria-hidden /></a>)}</div>
      </div>
    </div>
  );
}

function UserMenu() {
  const { t, pick } = useLang();
  const { user, logout } = useAuth();
  const navigate = useNavigate();
  const [open, setOpen] = useState(false);
  const loc = useLocation();
  useEffect(() => setOpen(false), [loc]);
  if (!user) return <Link className={btn('o', '!tw-py-2')} to="/login">{t('Sign in')}</Link>;
  const item = 'tw-flex tw-w-full tw-items-center tw-gap-3 tw-rounded-lg tw-px-3 tw-py-2 tw-text-sm tw-text-[#0B8FAC] hover:tw-bg-[#D2EBE7]';
  return (
    <div className="tw-relative" onBlur={(e) => !e.currentTarget.contains(e.relatedTarget) && setOpen(false)} onKeyDown={(e) => e.key === 'Escape' && setOpen(false)}>
      <button type="button" aria-expanded={open} onClick={() => setOpen(!open)} className="tw-flex tw-items-center tw-gap-1 tw-text-sm tw-text-[#444444]">{pick(user.nameEn, user.nameAr)}<ChevronDown size={14} aria-hidden /></button>
      {open && (
        <div className="tw-absolute tw-end-0 tw-top-full tw-z-40 tw-mt-2 tw-w-52 tw-rounded-xl tw-border tw-bg-white tw-p-2 tw-shadow-lg">
          {user.role === 'Patient' && (
            <>
              <Link className={item} to="/profile"><UserRound size={18} aria-hidden />{t('My Profile')}</Link>
              <Link className={item} to="/appointments"><CalendarDays size={18} aria-hidden />{t('My Appointments')}</Link>
              <Link className={item} to="/insurance"><ShieldPlus size={18} aria-hidden />{t('My Medical Insurance')}</Link>
            </>
          )}
          <button type="button" className={item} onClick={() => void logout().then(() => navigate('/login'))}><LogOut size={18} aria-hidden />{t('Logout')}</button>
        </div>
      )}
    </div>
  );
}

function PatientNav() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const physio = useQuery({ queryKey: ['physio-access'], queryFn: api.hasPhysioAccess, enabled: !!user });
  const links: [string, string][] = [
    ['/', t('Home')],
    ['/appointments', t('My Appointments')],
    ['/queue', pick('Live Queue', 'متابعة الدور المباشر')],
    ['/records', t('Medical History & Rx')],
    ['/messages', t('Doctor Chat')],
    ['/triage', t('AI Chat & Triage')],
  ];
  if (physio.data) links.push(['/physio', t('Smart Physical Therapy')]);
  return (
    <nav className="nabd-nav tw-flex tw-flex-wrap tw-gap-4 tw-text-sm" aria-label={t('Main menu')}>
      {links.map(([to, label]) => (
        <NavLink key={to} to={to} end={to === '/'} className={({ isActive }) => `tw-group tw-relative tw-py-1.5 tw-transition-colors tw-duration-300 hover:tw-text-[#0B8FAC] ${isActive ? 'tw-text-[#0B8FAC]' : 'tw-text-[#444444]'}`}>
          {({ isActive }) => <>{label}<span className={`tw-absolute tw-bottom-0 tw-start-0 tw-h-[2px] tw-rounded-full tw-bg-[#0B8FAC] tw-transition-all tw-duration-300 tw-ease-out ${isActive ? 'tw-w-full' : 'tw-w-0 group-hover:tw-w-full'}`} /></>}
        </NavLink>
      ))}
    </nav>
  );
}

export function Layout() {
  const { t } = useLang();
  const { user } = useAuth();
  const { theme, setTheme } = usePrefs();
  const book = useBook();
  const path = useLocation().pathname;
  // Booking opens over the home page, so it must not reset that page.
  const page = /^\/(book|checkout)/.test(path) ? '/' : path;
  useEffect(() => { window.scrollTo(0, 0); }, [page]);
  return (
    <div className="tw-min-h-screen">
      <a className="visually-hidden-focusable" href="#main">{t('Skip to content')}</a>
      <DemoBar />
      <ContactStrip />
      <header className="tw-sticky tw-top-0 tw-z-30 tw-border-b tw-bg-white">
        <div className="nabd-hdr tw-mx-auto tw-flex tw-max-w-6xl tw-flex-wrap tw-items-center tw-justify-between tw-gap-3 tw-px-6 tw-py-3">
          <Link to={homeFor(user?.role)} className="tw-flex tw-items-center tw-gap-2"><span className="tw-flex tw-h-10 tw-w-10 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#0B8FAC] tw-text-white"><HeartPulse size={22} aria-hidden /></span><span className="tw-text-xl tw-font-medium tw-text-[#0B8FAC]">{t('NABD')}</span></Link>
          {(!user || user.role === 'Patient') && <PatientNav />}
          <div className="nabd-actions tw-flex tw-items-center tw-gap-2">
            <button type="button" onClick={() => setTheme(theme === 'dark' ? 'light' : 'dark')} title={t('Toggle dark / light mode')} className="tw-flex tw-h-10 tw-w-10 tw-items-center tw-justify-center tw-rounded-full tw-border tw-text-[#444444]">{theme === 'dark' ? <Sun size={18} aria-hidden /> : <Moon size={18} aria-hidden />}</button>
            <UserMenu />
            <Btn cls="!tw-py-2.5" onClick={() => book()}>{t('Book Now')}</Btn>
          </div>
        </div>
      </header>
      <main id="main"><ErrorBoundary key={page}><Outlet /></ErrorBoundary></main>
    </div>
  );
}
