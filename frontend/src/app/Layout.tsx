import { CalendarDays, ChevronDown, Facebook, Instagram, Linkedin, LogOut, Mail, MapPin, Moon, ShieldPlus, Sun, Twitter, UserRound } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { BrandIcon, useBrandName } from '../components/BrandMark';
import { useBranches, useClinic } from '../components/catalogue';
import { Btn, btn } from '../components/ui';
import { useLang } from '../i18n';
import { homeFor, useAuth } from './auth';
import { NotificationBell } from '../features/notifications/NotificationBell';
import { DemoBar } from './DemoBar';
import { ErrorBoundary } from './ErrorBoundary';
import { usePrefs } from './prefs';
import { useBook } from './useBook';

const SOCIAL = { Facebook, Twitter, Linkedin, Instagram };

function ContactStrip() {
  const { pick, t } = useLang();
  const main = useBranches().data?.[0];
  const email = useClinic().data?.contactEmail;
  return (
    <aside aria-label={t('Contact us')} className="tw-hidden tw-bg-[#F5F5F5] tw-px-4 tw-py-2 tw-text-xs tw-text-slate-500 md:tw-block">
      <div className="tw-mx-auto tw-flex tw-max-w-7xl tw-items-center tw-justify-between">
        <div className="tw-flex tw-gap-6">
          <span className="tw-flex tw-items-center tw-gap-2"><span className="tw-text-brand"><MapPin size={14} aria-hidden /></span>{main && pick(main.addressEn, main.addressAr)}</span>
          <span className="tw-flex tw-items-center tw-gap-2"><span className="tw-text-brand"><Mail size={14} aria-hidden /></span>{email}</span>
        </div>
        <div className="tw-flex tw-gap-3">{Object.entries(SOCIAL).map(([name, Icon]) => <a key={name} href="#" onClick={(e) => e.preventDefault()} aria-label={`NABD ${name}`} className="hover:tw-text-brand"><Icon size={14} aria-hidden /></a>)}</div>
      </div>
    </aside>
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
  const item = 'tw-flex tw-w-full tw-items-center tw-gap-3 tw-rounded-lg tw-px-3 tw-py-2 tw-text-sm tw-text-brand hover:tw-bg-brand-soft';
  return (
    <div className="tw-relative" onBlur={(e) => !e.currentTarget.contains(e.relatedTarget) && setOpen(false)} onKeyDown={(e) => e.key === 'Escape' && setOpen(false)}>
      <button type="button" aria-expanded={open} onClick={() => setOpen(!open)} className="tw-flex tw-items-center tw-gap-1 tw-text-sm tw-text-[#444444]"><span className="nabd-name tw-truncate">{pick(user.nameEn, user.nameAr)}</span><ChevronDown size={14} aria-hidden /></button>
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
  const nav = useRef<HTMLElement>(null);
  const path = useLocation().pathname;
  // On small screens the links scroll sideways, so bring the current one into view.
  useEffect(() => { void nav.current?.querySelector('[aria-current=page]')?.scrollIntoView({ block: 'nearest', inline: 'center' }); }, [path]);
  const links: [string, string][] = [
    ['/', t('Home')],
    ['/appointments', t('My Appointments')],
    ['/queue', pick('Live Queue', 'متابعة الدور المباشر')],
    ['/records', t('Medical History & Rx')],
    ['/messages', t('Doctor Chat')],
    ['/triage', t('AI Chat & Triage')],
    ['/check-labs', t('Check Your Labs')],
    ['/exercises', t('Your Exercises')],
  ];
  return (
    <nav ref={nav} className="nabd-nav tw-flex tw-text-sm" aria-label={t('Main menu')}>
      {links.map(([to, label]) => (
        <NavLink key={to} to={to} end={to === '/'} className={({ isActive }) => `tw-group tw-relative tw-py-1.5 tw-transition-colors tw-duration-300 hover:tw-text-brand ${isActive ? 'tw-text-brand' : 'tw-text-[#444444]'}`}>
          {({ isActive }) => <>{label}<span className={`tw-absolute tw-bottom-0 tw-start-0 tw-h-[2px] tw-rounded-full tw-bg-brand tw-transition-all tw-duration-300 tw-ease-out ${isActive ? 'tw-w-full' : 'tw-w-0 group-hover:tw-w-full'}`} /></>}
        </NavLink>
      ))}
    </nav>
  );
}

export function Layout() {
  const { t } = useLang();
  const brand = useBrandName();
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
        <div className="nabd-hdr tw-mx-auto tw-flex tw-max-w-7xl tw-items-center tw-justify-between tw-px-4 tw-py-3">
          <Link to={homeFor(user?.role)} className="tw-flex tw-items-center tw-gap-2"><span className="tw-flex tw-h-10 tw-w-10 tw-items-center tw-justify-center tw-rounded-full tw-bg-brand tw-text-white"><BrandIcon size={brand.own ? 40 : 22} /></span><span className="tw-text-xl tw-font-medium tw-text-brand">{brand.name}</span></Link>
          {(!user || user.role === 'Patient') && <PatientNav />}
          <div className="nabd-actions tw-flex tw-items-center tw-gap-2">
            <button type="button" onClick={() => setTheme(theme === 'dark' ? 'light' : 'dark')} title={t('Toggle dark / light mode')} className="tw-flex tw-h-10 tw-w-10 tw-items-center tw-justify-center tw-rounded-full tw-border tw-text-[#444444]">{theme === 'dark' ? <Sun size={18} aria-hidden /> : <Moon size={18} aria-hidden />}</button>
            {user?.role === 'Patient' && <NotificationBell />}
            <UserMenu />
            <Btn cls="!tw-py-2.5" onClick={() => book()}>{t('Book Now')}</Btn>
          </div>
        </div>
      </header>
      <main id="main"><ErrorBoundary key={page}><Outlet /></ErrorBoundary></main>
    </div>
  );
}
