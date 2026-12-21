import { Eye, EyeOff, HeartPulse, Lock, LogIn, Mail, ShieldCheck, Stethoscope, UserRound, Users, X, Zap } from 'lucide-react';
import { BrandIcon, useBrandName } from '../../components/BrandMark';
import { useEffect, useId, useState, type FormEvent, type InputHTMLAttributes, type ReactNode } from 'react';
import { Link, Navigate, useLocation, useNavigate } from 'react-router-dom';
import { MOCK_OTP } from '../../api/mock';
import { homeFor, useAuth } from '../../app/auth';
import { DemoBar, useDemoLogin } from '../../app/DemoBar';
import { Btn, ErrorNote, Overlay, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { authService } from '../../services/authService';
import { usesServer } from '../../services/http';
import { isEmail, isStrongPassword } from './validation';

function Shell({ title, lead, children }: { title: string; lead: string; children: ReactNode }) {
  const { t } = useLang();
  const brand = useBrandName();
  const trust = [[ShieldCheck, t('Secure & Trusted')], [Zap, t('Fast Access')], [Users, t('Better Care')]] as const;
  return (
    <>
      <DemoBar />
      <div className="tw-flex tw-min-h-[calc(100vh-40px)] tw-bg-white">
        <aside aria-label={t('Together for a Healthier Life')} className="tw-relative tw-hidden tw-w-[45%] tw-flex-col tw-justify-between tw-overflow-hidden tw-bg-gradient-to-br tw-from-brand tw-via-brand-deep tw-to-brand-dark tw-p-10 tw-text-white md:tw-flex lg:tw-p-14">
          <div className="tw-absolute tw-inset-0 tw-bg-brand-dark/55" />
          <div className="tw-absolute -tw-bottom-10 -tw-end-10 tw-text-white/10"><Stethoscope size={420} strokeWidth={1} aria-hidden /></div>
          <div className="tw-absolute tw-start-1/3 tw-top-10 tw-text-white/5"><HeartPulse size={260} strokeWidth={1} aria-hidden /></div>
          <Link to="/" className="tw-relative tw-flex tw-items-center tw-gap-3 tw-text-2xl tw-font-medium"><BrandIcon size={40} />{brand.own ? brand.name : 'NABD'}</Link>
          <div className="tw-relative tw-space-y-4"><div className="tw-text-4xl tw-font-medium tw-leading-tight lg:tw-text-5xl">{t('Together for a Healthier Life')}</div><p className="tw-max-w-sm tw-text-lg tw-text-white/90">{t('Get the best care, anytime, anywhere.')}</p><div className="tw-h-0.5 tw-w-16 tw-bg-white/80" /></div>
          <div className="tw-relative tw-grid tw-grid-cols-3 tw-gap-4">{trust.map(([Icon, label], i) => <div key={label} className={`tw-flex tw-flex-col tw-items-center tw-gap-2 tw-text-center tw-text-sm ${i > 0 ? 'tw-border-s tw-border-white/25' : ''}`}><span className="tw-flex tw-h-14 tw-w-14 tw-items-center tw-justify-center tw-rounded-full tw-border tw-border-white/50"><Icon size={24} strokeWidth={1.5} aria-hidden /></span>{label}</div>)}</div>
        </aside>
        <main className="tw-flex tw-flex-1 tw-items-center tw-justify-center tw-p-6 md:tw-w-[55%]">
          <div className="tw-w-full tw-max-w-md tw-space-y-4">
            <Link to="/" className="tw-flex tw-items-center tw-gap-2 tw-text-xl tw-font-medium tw-text-brand md:tw-hidden"><BrandIcon size={30} />{brand.own ? brand.name : 'NABD'}</Link>
            <div><h1 className="tw-text-3xl tw-font-medium tw-text-[#444444]">{title}</h1><p className="tw-mt-1 tw-text-sm tw-text-slate-500">{lead}</p></div>
            {children}
          </div>
        </main>
      </div>
    </>
  );
}

const FieldError = ({ id, children }: { id?: string; children?: ReactNode }) => (children ? <div id={id} className="tw-mt-1 tw-text-xs tw-text-[#E0575B]">{children}</div> : null);

/** Input with its icon inside, as in the original. The label is for screen readers. */
function Field({ icon: Icon, label, error, end, ...rest }: { icon: typeof Mail; label: string; error?: string | false; end?: ReactNode } & InputHTMLAttributes<HTMLInputElement>) {
  const id = useId();
  return (
    <div>
      <div className={`tw-flex tw-items-center tw-gap-3 tw-rounded-2xl tw-border tw-bg-white tw-px-4 ${error ? 'tw-border-[#E0575B]' : ''}`}>
        <span className="tw-text-brand"><Icon size={18} aria-hidden /></span>
        <input aria-label={label} placeholder={label} aria-invalid={!!error} aria-describedby={error ? id : undefined} className="tw-min-w-0 tw-flex-1 !tw-border-0 tw-bg-transparent tw-py-3.5 tw-text-sm tw-outline-none" {...rest} />
        {end}
      </div>
      <FieldError id={id}>{error}</FieldError>
    </div>
  );
}

function PasswordField({ label, value, onChange, error, isNew }: { label: string; value: string; onChange: (v: string) => void; error?: string | false; isNew?: boolean }) {
  const { t } = useLang();
  const [show, setShow] = useState(false);
  const eye = <button type="button" onClick={() => setShow(!show)} className="tw-text-slate-500" title={t('Show / hide password')}>{show ? <Eye size={18} /> : <EyeOff size={18} />}</button>;
  return <Field icon={Lock} label={label} error={error} end={eye} type={show ? 'text' : 'password'} autoComplete={isNew ? 'new-password' : 'current-password'} value={value} onChange={(e) => onChange(e.target.value)} />;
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

const LINK = 'tw-text-brand hover:tw-underline disabled:tw-opacity-40';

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
      <Field icon={ShieldCheck} label={t('6-digit code')} dir="ltr" inputMode="numeric" autoComplete="one-time-code" maxLength={6} value={code} onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))} />
      {import.meta.env.DEV && !usesServer() && <p className="tw-text-xs tw-text-slate-500">{t('Demo mode sends no email. Use {{code}}.', { code: MOCK_OTP })}</p>}
      <button type="button" className={`tw-text-sm ${LINK}`} disabled={wait > 0 || send.busy} onClick={() => void send.run(async () => { await authService.resendCode(email); setWait(60); })}>
        {wait > 0 ? t('Send a new code in {{n}} s', { n: wait }) : t('Send a new code')}
      </button>
      <ErrorNote error={send.error} />
    </>
  );
}

/** Password reset window: an email first, then the code and the new password. */
function ForgotDialog({ start, onClose }: { start: string; onClose: () => void }) {
  const { t } = useLang();
  const [email, setEmail] = useState(start);
  const [sent, setSent] = useState(false);
  const [code, setCode] = useState('');
  const [password, setPassword] = useState('');
  const { busy, error, run } = useSubmit();
  const submit = (e: FormEvent) => {
    e.preventDefault();
    void run(async () => {
      if (!sent) { await authService.requestReset(email); setSent(true); return; }
      await authService.resetPassword(email, code, password);
      toast(t('Password changed. Sign in with the new one.'));
      onClose();
    });
  };
  const title = t('Reset your password');
  return (
    <Overlay label={title} onClose={onClose}>
      <form onSubmit={submit} className="tw-w-full tw-max-w-md tw-space-y-4 tw-rounded-2xl tw-bg-white tw-p-6 tw-text-[#444444] tw-shadow-2xl">
        <div className="tw-flex tw-items-center tw-justify-between"><h2 className="tw-text-lg tw-font-medium">{title}</h2><button type="button" aria-label={t('Close')} onClick={onClose}><X size={18} /></button></div>
        <p className="tw-text-sm tw-text-slate-500">{sent ? t('If an account exists for {{email}}, we sent it a code.', { email }) : t('Enter your email and we’ll send you a code.')}</p>
        {sent ? (
          <>
            <OtpFields email={email} code={code} setCode={setCode} />
            <PasswordField label={t('New password')} isNew value={password} onChange={setPassword} error={!!password && !isStrongPassword(password) && t('Use at least 8 characters, with a letter and a number')} />
          </>
        ) : <input type="email" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} aria-label={t('Email Address')} placeholder={t('Email Address')} className="tw-w-full tw-rounded-xl tw-border tw-p-3 tw-text-sm" />}
        <ErrorNote error={error} />
        <Btn type="submit" cls="tw-w-full" disabled={busy || !isEmail(email) || (sent && (code.length !== 6 || !isStrongPassword(password)))}>{sent ? t('Change password') : t('Send code')}</Btn>
      </form>
    </Overlay>
  );
}

function useRoles() {
  const { t, pick } = useLang();
  return [pick('Patient', 'مريض'), pick('Doctor', 'طبيب'), t('Clinic Admin')];
}

/** One-click demo sign-in. Development only. */
function QuickDemo() {
  const { t } = useLang();
  const roles = useRoles();
  const enter = useDemoLogin();
  return <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-center tw-gap-2 tw-border-t tw-pt-3 tw-text-xs tw-text-slate-500">{t('Quick demo:')}{roles.map((r, i) => <button key={r} type="button" onClick={() => void enter(['patient', 'sara', 'admin'][i])} className="tw-rounded-full tw-border tw-px-3 tw-py-1 hover:tw-bg-brand-soft">{r}</button>)}</div>;
}

export function LoginPage({ forgot }: { forgot?: boolean }) {
  const { t } = useLang();
  const { user, refresh } = useAuth();
  const navigate = useNavigate();
  const from = (useLocation().state as { from?: string } | null)?.from;
  // The tabs are only a visual hint. The account itself decides the role.
  const [tab, setTab] = useState(0);
  const [f, setF] = useState({ email: '', password: '', remember: true });
  const [checked, setChecked] = useState(false);
  const [reset, setReset] = useState(!!forgot);
  const { busy, error, run } = useSubmit();
  const roles = useRoles();
  if (user) return <Navigate to={user.role === 'Patient' && from ? from : homeFor(user.role)} replace />;
  const submit = (e: FormEvent) => {
    e.preventDefault();
    setChecked(true);
    if (!isEmail(f.email) || !f.password) return;
    void run(async () => { await authService.login(f.email, f.password, f.remember); await refresh(); });
  };
  const closeReset = () => { setReset(false); if (forgot) void navigate('/login', { replace: true }); };
  return (
    <Shell title={t('Welcome Back!')} lead={t('Login to continue')}>
      <form onSubmit={submit} noValidate className="tw-space-y-4">
        <div className="tw-grid tw-grid-cols-3 tw-gap-1 tw-rounded-full tw-bg-brand-soft tw-p-1 tw-text-[#444444]">{roles.map((r, i) => <button key={r} type="button" aria-pressed={tab === i} onClick={() => setTab(i)} className={`tw-rounded-full tw-py-1.5 tw-text-xs ${tab === i ? 'tw-bg-brand tw-text-white' : ''}`}>{r}</button>)}</div>
        <Field icon={Mail} label={t('Email Address')} type="email" autoComplete="email" error={checked && !isEmail(f.email) && t('Enter a valid email address')} value={f.email} onChange={(e) => setF({ ...f, email: e.target.value })} />
        <PasswordField label={t('Password')} error={checked && !f.password && t('Enter your password')} value={f.password} onChange={(password) => setF({ ...f, password })} />
        <div className="tw-flex tw-items-center tw-justify-between tw-text-sm">
          <label className="tw-flex tw-cursor-pointer tw-items-center tw-gap-2"><input type="checkbox" checked={f.remember} onChange={(e) => setF({ ...f, remember: e.target.checked })} className="tw-h-4 tw-w-4 tw-accent-brand" />{t('Remember Me')}</label>
          <button type="button" onClick={() => setReset(true)} className={LINK}>{t('Forgot Password?')}</button>
        </div>
        <ErrorNote error={error} />
        <Btn type="submit" cls="tw-w-full !tw-rounded-2xl !tw-py-3.5" disabled={busy}><LogIn size={18} aria-hidden />{t('Login')}</Btn>
      </form>
      <div className="tw-flex tw-items-center tw-gap-3 tw-text-xs tw-text-slate-500"><span className="tw-h-px tw-flex-1 tw-bg-[#DDDDDD]" />{t('OR')}<span className="tw-h-px tw-flex-1 tw-bg-[#DDDDDD]" /></div>
      {/* Google sign-in is not connected, so the button stays disabled. */}
      <button type="button" disabled className="tw-flex tw-w-full tw-items-center tw-justify-center tw-gap-3 tw-rounded-2xl tw-border tw-bg-white tw-py-3 tw-text-sm tw-transition hover:tw-bg-[#F8FAFC] disabled:tw-opacity-60"><span className="tw-text-lg tw-font-medium" style={{ color: '#4285F4' }} aria-hidden>G</span>{t('Continue with Google')}</button>
      <div className="tw-text-center tw-text-sm tw-text-slate-500">{t('Don’t have an account?')} <Link to="/register" state={{ from }} className={LINK}>{t('Create Account')}</Link></div>
      {import.meta.env.DEV && !usesServer() && <QuickDemo />}
      {reset && <ForgotDialog start={f.email} onClose={closeReset} />}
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
    dob: !f.dob ? t('Date of birth is required') : f.dob > today && t('Enter a valid date of birth'),
  };
  const show = (k: keyof typeof errors) => checked && errors[k];
  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (step === 'code') return void run(async () => { await authService.verifyEmail(f.email, code); await refresh(); });
    setChecked(true);
    if (Object.values(errors).some(Boolean) || !f.gender) return;
    const gender = f.gender;
    void run(async () => { await authService.register({ ...f, gender }); setStep('code'); });
  };
  if (step === 'code') {
    return (
      <Shell title={t('Confirm your email')} lead={t('Enter the code we sent to {{email}}. It expires in 10 minutes.', { email: f.email })}>
        <form onSubmit={submit} className="tw-space-y-4">
          <OtpFields email={f.email} code={code} setCode={setCode} />
          <ErrorNote error={error} />
          <Btn type="submit" cls="tw-w-full !tw-rounded-2xl !tw-py-3.5" disabled={busy || code.length !== 6}>{t('Confirm')}</Btn>
          <div className="tw-text-center tw-text-sm"><button type="button" className={LINK} onClick={() => setStep('form')}>{t('Change email')}</button></div>
        </form>
      </Shell>
    );
  }
  const genders = [['m', t('Male')], ['f', t('Female')]] as const;
  return (
    <Shell title={t('Create Account')} lead={t('Register as a patient to continue')}>
      <form onSubmit={submit} noValidate className="tw-space-y-4">
        <Field icon={UserRound} label={t('Full name')} autoComplete="name" error={show('name')} value={f.name} onChange={(e) => setF({ ...f, name: e.target.value })} />
        <Field icon={Mail} label={t('Email Address')} type="email" autoComplete="email" error={show('email')} value={f.email} onChange={(e) => setF({ ...f, email: e.target.value })} />
        <PasswordField label={t('Password')} isNew value={f.password} onChange={(password) => setF({ ...f, password })} error={show('password')} />
        <div>
          <div className="tw-grid tw-grid-cols-2 tw-gap-2">{genders.map(([k, label]) => <button key={k} type="button" aria-pressed={f.gender === k} onClick={() => setF({ ...f, gender: k })} className={`tw-rounded-2xl tw-border tw-p-3 tw-text-sm ${f.gender === k ? 'tw-border-brand tw-bg-brand-soft tw-text-[#444444]' : ''}`}>{label}</button>)}</div>
          <FieldError>{show('gender')}</FieldError>
        </div>
        <div>
          <label htmlFor="r-dob" className="tw-text-xs tw-text-slate-500">{t('Date of birth')}</label>
          <input id="r-dob" type="date" max={today} value={f.dob} onChange={(e) => setF({ ...f, dob: e.target.value })} className="tw-w-full tw-rounded-2xl tw-border tw-p-3 tw-text-sm" />
          <FieldError>{show('dob')}</FieldError>
        </div>
        <ErrorNote error={error} />
        <Btn type="submit" cls="tw-w-full !tw-rounded-2xl !tw-py-3.5" disabled={busy}><LogIn size={18} aria-hidden />{t('Create Account')}</Btn>
      </form>
      <div className="tw-text-center tw-text-sm tw-text-slate-500">{t('Already have an account?')} <Link to="/login" className={LINK}>{t('Login')}</Link></div>
      {import.meta.env.DEV && !usesServer() && <QuickDemo />}
    </Shell>
  );
}
