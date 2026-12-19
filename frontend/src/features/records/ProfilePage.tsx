import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useState, type FormEvent, type ReactNode } from 'react';
import { api, type PatientRecord } from '../../api';
import { Card, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';

const BLOOD = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const split = (v: string) => v.split(/[,،]/).map((x) => x.trim()).filter(Boolean);

function Row({ id, label, children }: { id: string; label: string; children: ReactNode }) {
  return <div className="col-md-6"><label className="form-label" htmlFor={id}>{label}</label>{children}</div>;
}

function ProfileForm({ p }: { p: PatientRecord }) {
  const { t, lang } = useLang();
  const qc = useQueryClient();
  const nameKey = lang === 'ar' ? 'nameAr' : 'nameEn';
  const [f, setF] = useState({ name: p[nameKey], phone: p.phone, dob: p.dob, area: p.area, bloodType: p.bloodType, allergies: p.allergies.join(', '), chronic: p.chronic.join(', ') });
  const save = useMutation({
    mutationFn: () => api.updateProfile({ [nameKey]: f.name.trim(), phone: f.phone.trim(), dob: f.dob, area: f.area.trim(), bloodType: f.bloodType, allergies: split(f.allergies), chronic: split(f.chronic) }),
    onSuccess: () => { toast(t('Profile saved')); void qc.invalidateQueries(); },
  });
  const phoneOk = !f.phone.trim() || /^\+?[\d\s-]{8,16}$/.test(f.phone.trim());
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  return (
    <Card>
      <form onSubmit={submit}>
        <div className="row g-3">
          <Row id="p-name" label={t('Full name')}><input id="p-name" className="form-control" value={f.name} onChange={set('name')} /></Row>
          <Row id="p-email" label={t('Email')}><input id="p-email" className="form-control" dir="ltr" value={p.email} disabled /></Row>
          <Row id="p-phone" label={t('Mobile number')}>
            <input id="p-phone" type="tel" dir="ltr" autoComplete="tel" className={`form-control ${phoneOk ? '' : 'is-invalid'}`} value={f.phone} onChange={set('phone')} />
            {!phoneOk && <div className="invalid-feedback">{t('Enter a valid phone number')}</div>}
          </Row>
          <Row id="p-dob" label={t('Date of birth')}><input id="p-dob" type="date" className="form-control" value={f.dob} onChange={set('dob')} /></Row>
          <Row id="p-area" label={t('Area')}><input id="p-area" className="form-control" value={f.area} onChange={set('area')} /></Row>
          <Row id="p-blood" label={t('Blood type')}>
            <select id="p-blood" className="form-select" value={f.bloodType} onChange={set('bloodType')}><option value="">{t('Select')}</option>{BLOOD.map((b) => <option key={b}>{b}</option>)}</select>
          </Row>
          <Row id="p-all" label={t('Allergies')}><input id="p-all" className="form-control" placeholder={t('Separate with commas')} value={f.allergies} onChange={set('allergies')} /></Row>
          <Row id="p-chr" label={t('Chronic conditions')}><input id="p-chr" className="form-control" placeholder={t('Separate with commas')} value={f.chronic} onChange={set('chronic')} /></Row>
        </div>
        <div className="mt-3"><ErrorNote error={save.error} /></div>
        <button className="btn btn-primary mt-3" disabled={!f.name.trim() || !phoneOk || save.isPending}>{t('Save')}</button>
      </form>
    </Card>
  );
}

export function ProfilePage() {
  const { t, lang } = useLang();
  const q = useQuery({ queryKey: ['profile'], queryFn: api.profile });
  return <div className="container py-4" style={{ maxWidth: '52rem' }}><PageTitle>{t('My profile')}</PageTitle><Load q={q}>{(p) => <ProfileForm key={lang} p={p} />}</Load></div>;
}

export function InsurancePage() {
  const { t, pick, date } = useLang();
  const q = useQuery({ queryKey: ['profile'], queryFn: api.profile });
  return (
    <div className="container py-4" style={{ maxWidth: '40rem' }}>
      <PageTitle>{t('My insurance')}</PageTitle>
      <Card>
        <Load q={q}>
          {({ insurance: i }) => !i ? <Empty>{t('No insurance on file. Contact the clinic to add it.')}</Empty> : (
            <dl className="row mb-0">
              <dt className="col-5">{t('Provider')}</dt><dd className="col-7">{pick(i.providerEn, i.providerAr)}</dd>
              <dt className="col-5">{t('Policy number')}</dt><dd className="col-7" dir="auto">{i.policyNumber}</dd>
              <dt className="col-5">{t('Coverage')}</dt><dd className="col-7">{i.coveragePercent}%</dd>
              <dt className="col-5">{t('Valid until')}</dt><dd className="col-7">{date(i.validUntil)}</dd>
            </dl>
          )}
        </Load>
      </Card>
    </div>
  );
}
