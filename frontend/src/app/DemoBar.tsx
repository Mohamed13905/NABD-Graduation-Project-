import { useQueryClient } from '@tanstack/react-query';
import { useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { useLang } from '../i18n';
import { usesServer } from '../services/http';
import { homeFor, useAuth } from './auth';
import { usePrefs } from './prefs';

/** Signs in to a demo account. Used only in development. */
export function useDemoLogin() {
  const { refresh } = useAuth();
  const navigate = useNavigate();
  return async (name: string) => {
    const u = await api.login(`${name}@nabd.test`, DEMO_PASSWORD);
    await refresh();
    navigate(homeFor(u.role));
  };
}

function DemoRoles() {
  const { t } = useLang();
  const { user, logout } = useAuth();
  const enter = useDemoLogin();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const onLogin = /^\/(login|register|forgot)/.test(useLocation().pathname);
  const [physio, setPhysio] = useState('null');
  const role = onLogin ? 0 : user?.role === 'Doctor' ? 2 : user?.role === 'Admin' ? 3 : 1;
  const roles: [string, () => void][] = [
    [t('Auth / Login'), () => void logout().then(() => navigate('/login'))],
    [t('Patient Portal'), () => void enter('patient')],
    [t('Doctor Workspace'), () => void enter('sara')],
    [t('Clinic Admin'), () => void enter('admin')],
  ];
  const setDemo = (v: string) => {
    setPhysio(v);
    api.setPhysioDemo(JSON.parse(v) as boolean | null);
    void qc.invalidateQueries();
  };
  return (
    <>
      <span className="tw-text-white/60">{t('Demo role')}</span>
      <div className="tw-flex tw-gap-1">{roles.map(([label, go], i) => <button key={label} type="button" aria-pressed={role === i} onClick={go} className={`tw-rounded-full tw-px-3 tw-py-1 ${role === i ? 'tw-bg-brand' : 'tw-bg-white/10'}`}>{label}</button>)}</div>
      {role === 1 && (
        <label className="tw-flex tw-items-center tw-gap-1">{t('Demo PT booking')}
          <select id="demo-pt" className="tw-rounded tw-px-1" value={physio} onChange={(e) => setDemo(e.target.value)}>
            <option value="null">{t('From bookings')}</option><option value="true">{t('With booking')}</option><option value="false">{t('Without booking')}</option>
          </select>
        </label>
      )}
    </>
  );
}

/** Dark strip at the top: the language switch, plus demo roles in development. */
export function DemoBar() {
  const { lang, setLang } = usePrefs();
  const { t } = useLang();
  return (
    <aside aria-label={t('Site options')} className="nabd-demo tw-flex tw-items-center tw-justify-between tw-gap-2 tw-bg-[#333333] tw-px-4 tw-py-1.5 tw-text-xs tw-text-white">
      {/* Demo accounts exist only in the demo data. */}
      {import.meta.env.DEV && !usesServer() ? <DemoRoles /> : <span />}
      <button type="button" onClick={() => setLang(lang === 'ar' ? 'en' : 'ar')} className="tw-rounded-full tw-border tw-border-white/40 tw-px-3 tw-py-1">{lang === 'ar' ? 'EN (LTR)' : 'AR (RTL)'}</button>
    </aside>
  );
}
