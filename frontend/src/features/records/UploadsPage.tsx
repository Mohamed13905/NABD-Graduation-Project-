import { useMutation, useQuery } from '@tanstack/react-query';
import { Phone } from 'lucide-react';
import { useState, type FormEvent } from 'react';
import { api, toAttachment } from '../../api';
import { useSpecialties } from '../../components/catalogue';
import { Card, Empty, ErrorNote, Load, PageTitle, toast } from '../../components/ui';
import { useLang } from '../../i18n';
import { PatientCaseCard } from '../triage/PatientCaseCard';

export function UploadsPage() {
  const { t, pick } = useLang();
  const specialties = useSpecialties();
  const cases = useQuery({ queryKey: ['my-cases'], queryFn: api.myCases });
  const [key, setKey] = useState('');
  const [note, setNote] = useState('');
  const [file, setFile] = useState<File | null>(null);
  const [formKey, setFormKey] = useState(0);
  const send = useMutation({
    mutationFn: async (f: File) => api.uploadStudy(key, toAttachment(f), note),
    onSuccess: () => { setFile(null); setNote(''); setFormKey((n) => n + 1); toast(t('Sent to the doctor')); },
  });
  const submit = (e: FormEvent) => { e.preventDefault(); if (file) send.mutate(file); };
  return (
    <div className="container py-4">
      <PageTitle lead={t('A doctor reviews your file. No AI analysis is done.')}>{t('Radiology & lab uploads')}</PageTitle>
      <div className="row g-4">
        <div className="col-lg-6">
          <Card title={t('New upload')}>
            <form key={formKey} onSubmit={submit}>
              <label className="form-label" htmlFor="up-sp">{t('Which specialty should review it?')}</label>
              <select id="up-sp" className="form-select mb-3" value={key} onChange={(e) => setKey(e.target.value)}>
                <option value="">{t('Select')}</option>
                {specialties.data?.filter((s) => s.isBookable && s.isActive).map((s) => <option key={s.key} value={s.key}>{pick(s.nameEn, s.nameAr)}</option>)}
              </select>
              <label className="form-label" htmlFor="up-file">{t('X-ray, MRI or lab result (image or PDF, up to 10 MB)')}</label>
              <input id="up-file" type="file" className="form-control mb-3" accept="image/jpeg,image/png,image/webp,application/pdf" onChange={(e) => setFile(e.target.files?.[0] ?? null)} />
              <label className="form-label" htmlFor="up-note">{t('Note for the doctor (optional)')}</label>
              <textarea id="up-note" className="form-control mb-3" rows={3} maxLength={1000} dir="auto" value={note} onChange={(e) => setNote(e.target.value)} />
              <ErrorNote error={send.error} />
              {send.data?.isEmergency && <div className="alert alert-danger" role="alert">{t('This may be an emergency. Do not wait for a reply.')} <a className="fw-bold text-reset" href="tel:123"><Phone size={14} aria-hidden /> {t('Call 123')}</a></div>}
              <button className="btn btn-primary mt-2" disabled={!key || !file || send.isPending}>{t('Send to doctor')}</button>
            </form>
          </Card>
        </div>
        <div className="col-lg-6">
          <Card title={t('My uploads')}>
            <Load q={cases}>
              {(all) => {
                const mine = all.filter((c) => c.kind === 'Upload');
                return mine.length ? <div className="d-flex flex-column gap-3">{mine.map((c) => <PatientCaseCard key={c.id} c={c} />)}</div> : <Empty>{t('Nothing here yet.')}</Empty>;
              }}
            </Load>
          </Card>
        </div>
      </div>
    </div>
  );
}
