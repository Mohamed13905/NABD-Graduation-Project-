import { useNavigate } from 'react-router-dom';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { tk, useLang } from '../i18n';
import { homeFor, useAuth } from './auth';

const ACCOUNTS: [string, string][] = [
  ['patient@nabd.test', tk('Patient')],
  ['sara@nabd.test', tk('Doctor: Internal Medicine')],
  ['mariam@nabd.test', tk('Doctor: Physical Therapy')],
  ['admin@nabd.test', tk('Clinic admin')],
];

/** Quick sign-in for local development. Left out of production builds. */
export function DemoBar() {
  const { t } = useLang();
  const { user, refresh } = useAuth();
  const navigate = useNavigate();
  if (!import.meta.env.DEV) return null;
  const enter = async (email: string) => {
    const u = await api.login(email, DEMO_PASSWORD);
    await refresh();
    navigate(homeFor(u.role));
  };
  return (
    <div className="nabd-demo py-1">
      <div className="container-xl d-flex flex-wrap align-items-center gap-2">
        <span>{t('Development demo. Sign in as:')}</span>
        {ACCOUNTS.map(([email, label]) => (
          <button key={email} type="button" className="btn btn-sm py-0" aria-pressed={user?.email === email} onClick={() => void enter(email)}>{t(label)}</button>
        ))}
      </div>
    </div>
  );
}
