import { Eye, EyeOff } from 'lucide-react';
import { useEffect, useId, useState, type FormEvent, type ReactNode } from 'react';
import { Link, Navigate, useLocation, useNavigate } from 'react-router-dom';
import { api } from '../../api';
import { MOCK_OTP } from '../../api/mock';
import { homeFor, useAuth } from '../../app/auth';
import { DemoBar } from '../../app/DemoBar';
import { Brand, PrefButtons } from '../../app/Layout';
import { ErrorNote, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { isEmail, isStrongPassword } from './validation';

function Shell({ title, lead, children }: { title: string; lead: string; children: ReactNode }) {
  const { t } = useLang();
  return (
    <>
      <DemoBar />
      <div className="row g-0 min-vh-100">
        <aside className="col-md-5 nabd-hero d-none d-md-flex flex-column justify-content-center p-5">
          <p className="display-6 fw-bold">{t('Together for a healthier life')}</p>
          <p className="fs-5">{t('Get the best care, anytime, anywhere.')}</p>
        </aside>
        <main className="col-md-7 d-flex flex-column p-4">
          <div className="d-flex justify-content-between align-items-center gap-2">
            <Link to="/" className="text-decoration-none"><Brand /></Link>
            <div className="d-flex gap-2"><PrefButtons /></div>
          </div>
          <div className="m-auto w-100 py-4" style={{ maxWidth: '28rem' }}>
            <h1 className="h2 mb-1">{title}</h1>
            <p className="text-body-secondary">{lead}</p>
            {children}
          </div>
        </main>
      </div>
    </>
  );
}

function Field({ label, error, children }: { label: string; error?: string | false; children: (p: { id: string; className: string; 'aria-invalid': boolean; 'aria-describedby'?: string }) => ReactNode }) {
  const id = useId();
  return (
    <div className="mb-3">
      <label className="form-label" htmlFor={id}>{label}</label>
      {children({ id, className: `form-control ${error ? 'is-invalid' : ''}`, 'aria-invalid': !!error, 'aria-describedby': error ? `${id}-e` : undefined })}
      {error && <div id={`${id}-e`} className="text-danger small mt-1">{error}</div>}
    </div>
  );
}

function PasswordField({ label, value, onChange, error, isNew }: { label: string; value: string; onChange: (v: string) => void; error?: string | false; isNew?: boolean }) {
  const { t } = useLang();
  const [show, setShow] = useState(false);
  return (
    <Field label={label} error={error}>
      {(p) => (
        <div className="input-group">
          <input {...p} type={show ? 'text' : 'password'} dir="ltr" autoComplete={isNew ? 'new-password' : 'current-password'} value={value} onChange={(e) => onChange(e.target.value)} />
          <button type="button" className="btn btn-outline-secondary rounded-end" aria-label={show ? t('Hide password') : t('Show password')} onClick={() => setShow(!show)}>{show ? <Eye size={18} /> : <EyeOff size={18} />}</button>
        </div>
      )}
    </Field>
  );
}

/** Runs a form action, tracking its busy and error states. */
function useSubmit() {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const run = async (fn: () => Promise<void>) => {
    setBusy(true);
    setError(null);
    try { await fn(); } catch (e) { setError(e); } finally { setBusy(false); }
  };
  return { busy, error, run };
}

function OtpFields({ email, code, setCode }: { email: string; code: string; setCode: (v: string) => void }) {
  const { t } = useLang();
  const [wait, setWait] = useState(60);
  const send = useSubmit();
  useEffect(() => {
    if (wait <= 0) return;
    const timer = setTimeout(() => setWait(wait - 1), 1000);
    return () => clearTimeout(timer);
  }, [wait]);
  return (
    <>
      <Field label={t('6-digit code')}>
        {(p) => <input {...p} dir="ltr" inputMode="numeric" autoComplete="one-time-code" maxLength={6} value={code} onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))} />}
      </Field>
      {import.meta.env.DEV && <p className="small text-body-secondary">{t('Demo mode sends no email. Use {{code}}.', { code: MOCK_OTP })}</p>}
      <button type="button" className="btn btn-link px-0 mb-2" disabled={wait > 0 || send.busy} onClick={() => void send.run(async () => { await api.sendOtp(email); setWait(60); })}>
        {wait > 0 ? t('Send a new code in {{n}} s', { n: wait }) : t('Send a new code')}
      </button>
      <ErrorNote error={send.error} />
    </>
  );
}

export function LoginPage() {
  const { t } = useLang();
  const { user, refresh } = useAuth();
  const from = (useLocation().state as { from?: string } | null)?.from;
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const { busy, error, run } = useSubmit();
  if (user) return <Navigate to={user.role === 'Patient' && from ? from : homeFor(user.role)} replace />;
  const submit = (e: FormEvent) => {
    e.preventDefault();
    void run(async () => { await api.login(email, password); await refresh(); });
  };
  return (
    <Shell title={t('Welcome back')} lead={t('Sign in to continue')}>
      <form onSubmit={submit} noValidate>
        <Field label={t('Email')}>{(p) => <input {...p} type="email" dir="ltr" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />}</Field>
        <PasswordField label={t('Password')} value={password} onChange={setPassword} />
        <div className="mb-3"><Link to="/forgot-password">{t('Forgot password?')}</Link></div>
        <ErrorNote error={error} />
        <button className="btn btn-primary w-100 mt-3" disabled={busy || !isEmail(email) || !password}>{busy ? t('Please wait…') : t('Sign in')}</button>
      </form>
      <p className="text-center mt-4 mb-0">{t('Don’t have an account?')} <Link to="/register" state={{ from }}>{t('Create account')}</Link></p>
    </Shell>
  );
}

export function RegisterPage() {
  const { t } = useLang();
  const { user, refresh } = useAuth();
  const from = (useLocation().state as { from?: string } | null)?.from;
  const [f, setF] = useState({ name: '', email: '', password: '', gender: '' as '' | 'm' | 'f', dob: '' });
  const [checked, setChecked] = useState(false);
  const [step, setStep] = useState<'form' | 'code'>('form');
  const [code, setCode] = useState('');
  const { busy, error, run } = useSubmit();
  if (user) return <Navigate to={user.role === 'Patient' && from ? from : homeFor(user.role)} replace />;
  const today = new Date().toISOString().slice(0, 10);
  const errors = {
    name: !f.name.trim() && t('Full name is required'),
    email: !isEmail(f.email) && t('Enter a valid email address'),
    password: !isStrongPassword(f.password) && t('Use at least 8 characters, with a letter and a number'),
    gender: !f.gender && t('Select gender'),
    dob: (!f.dob || f.dob > today) && t('Enter a valid date of birth'),
  };
  const show = (k: keyof typeof errors) => checked && errors[k];
  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (step === 'code') return void run(async () => { await api.verifyOtp(f.email, code); await refresh(); });
    setChecked(true);
    if (Object.values(errors).some(Boolean) || !f.gender) return;
    const gender = f.gender;
    void run(async () => { await api.register({ ...f, gender }); setStep('code'); });
  };
  if (step === 'code') {
    return (
      <Shell title={t('Confirm your email')} lead={t('Enter the code we sent to {{email}}. It expires in 10 minutes.', { email: f.email })}>
        <form onSubmit={submit}>
          <OtpFields email={f.email} code={code} setCode={setCode} />
          <ErrorNote error={error} />
          <button className="btn btn-primary w-100 mt-2" disabled={busy || code.length !== 6}>{t('Confirm')}</button>
          <button type="button" className="btn btn-link w-100 mt-1" onClick={() => setStep('form')}>{t('Change email')}</button>
        </form>
      </Shell>
    );
  }
  return (
    <Shell title={t('Create account')} lead={t('Register as a patient to continue')}>
      <form onSubmit={submit} noValidate>
        <Field label={t('Full name')} error={show('name')}>{(p) => <input {...p} autoComplete="name" value={f.name} onChange={(e) => setF({ ...f, name: e.target.value })} />}</Field>
        <Field label={t('Email')} error={show('email')}>{(p) => <input {...p} type="email" dir="ltr" autoComplete="email" value={f.email} onChange={(e) => setF({ ...f, email: e.target.value })} />}</Field>
        <PasswordField label={t('Password')} isNew value={f.password} onChange={(password) => setF({ ...f, password })} error={show('password')} />
        <div className="row">
          <div className="col-sm-6">
            <Field label={t('Gender')} error={show('gender')}>
              {(p) => (
                <select {...p} className={p.className.replace('form-control', 'form-select')} value={f.gender} onChange={(e) => setF({ ...f, gender: e.target.value as 'm' | 'f' })}>
                  <option value="">{t('Select')}</option><option value="f">{t('Female')}</option><option value="m">{t('Male')}</option>
                </select>
              )}
            </Field>
          </div>
          <div className="col-sm-6">
            <Field label={t('Date of birth')} error={show('dob')}>{(p) => <input {...p} type="date" max={today} value={f.dob} onChange={(e) => setF({ ...f, dob: e.target.value })} />}</Field>
          </div>
        </div>
        <p className="small text-body-secondary">{t('This is a demo. Do not use a real password or real medical details.')}</p>
        <ErrorNote error={error} />
        <button className="btn btn-primary w-100 mt-2" disabled={busy}>{busy ? t('Please wait…') : t('Create account')}</button>
      </form>
      <p className="text-center mt-4 mb-0">{t('Already have an account?')} <Link to="/login">{t('Sign in')}</Link></p>
    </Shell>
  );
}

export function ForgotPage() {
  const { t } = useLang();
  const navigate = useNavigate();
  const [email, setEmail] = useState('');
  const [sent, setSent] = useState(false);
  const [code, setCode] = useState('');
  const [password, setPassword] = useState('');
  const { busy, error, run } = useSubmit();
  const submit = (e: FormEvent) => {
    e.preventDefault();
    void run(async () => {
      if (!sent) { await api.sendOtp(email); setSent(true); return; }
      await api.resetPassword(email, code, password);
      toast(t('Password changed. Sign in with the new one.'));
      navigate('/login');
    });
  };
  return (
    <Shell title={t('Reset your password')} lead={sent ? t('If an account exists for {{email}}, we sent it a code.', { email }) : t('Enter your email and we’ll send you a code.')}>
      <form onSubmit={submit}>
        {sent ? (
          <>
            <OtpFields email={email} code={code} setCode={setCode} />
            <PasswordField label={t('New password')} isNew value={password} onChange={setPassword} error={!!password && !isStrongPassword(password) && t('Use at least 8 characters, with a letter and a number')} />
          </>
        ) : (
          <Field label={t('Email')}>{(p) => <input {...p} type="email" dir="ltr" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />}</Field>
        )}
        <ErrorNote error={error} />
        <button className="btn btn-primary w-100 mt-2" disabled={busy || !isEmail(email) || (sent && (code.length !== 6 || !isStrongPassword(password)))}>{sent ? t('Change password') : t('Send code')}</button>
      </form>
      <p className="text-center mt-4 mb-0"><Link to="/login">{t('Back to sign in')}</Link></p>
    </Shell>
  );
}
