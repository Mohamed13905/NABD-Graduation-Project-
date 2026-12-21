import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Camera, ChevronDown, FileText, ShieldPlus, Upload, UserRound, X } from 'lucide-react';
import { useState, type FormEvent, type ReactNode } from 'react';
import { useNavigate } from 'react-router-dom';
import type { PatientRecord, Visit } from '../../api';
import { DocTile } from '../../components/Attachment';
import { useDoctors, useNames, useProfile } from '../../components/catalogue';
import { Btn, Card, ErrorNote, Load, Muted, Overlay, Page, shrinkImage, Tag, toast, useFilePicker } from '../../components/ui';
import { useLang } from '../../i18n';
import { profileService } from '../../services/catalogueService';
import { recordsService } from '../../services/recordsService';
import { ageOf } from './age';
import { Prescription } from './Prescription';

const BLOOD = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const AREAS = [['Maadi', 'المعادي'], ['Nasr City', 'مدينة نصر'], ['Heliopolis', 'مصر الجديدة'], ['Sheikh Zayed', 'الشيخ زايد'], ['New Cairo', 'القاهرة الجديدة']];
const INPUT = 'tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm';
const split = (v: string) => v.split(/[,،]/).map((x) => x.trim()).filter(Boolean);

const Row = ({ id, label, required, children }: { id: string; label: string; required?: boolean; children: ReactNode }) => (
  <div className="tw-grid tw-items-center tw-gap-2 md:tw-grid-cols-4"><label htmlFor={id} className="tw-text-sm md:tw-text-end">{label}{required && <span className="tw-text-[#E0575B]"> *</span>}</label><div className="md:tw-col-span-3">{children}</div></div>
);

function PersonalInfo({ p }: { p: PatientRecord }) {
  const { t, lang, pick } = useLang();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const nameKey = lang === 'ar' ? 'nameAr' : 'nameEn';
  const [f, setF] = useState({ name: p[nameKey], phone: p.phone, dob: p.dob, area: p.area, bloodType: p.bloodType, allergies: p.allergies.join(', '), chronic: p.chronic.join(', '), photo: p.photo });
  const [photoError, setPhotoError] = useState<unknown>(null);
  const save = useMutation({
    mutationFn: () => profileService.update(p, { [nameKey]: f.name.trim(), phone: f.phone.trim(), dob: f.dob, area: f.area, bloodType: f.bloodType, allergies: split(f.allergies), chronic: split(f.chronic), photo: f.photo }),
    onSuccess: () => { toast(t('Profile saved')); void qc.invalidateQueries(); },
  });
  const [picker, openPicker] = useFilePicker('image/jpeg,image/png,image/webp', ([file]) => {
    setPhotoError(null);
    shrinkImage(file, 256).then((photo) => setF((x) => ({ ...x, photo })), () => setPhotoError(new Error(t('This image could not be opened.'))));
  });
  const phoneOk = !f.phone.trim() || /^\+?[\d\s-]{8,16}$/.test(f.phone.trim());
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });
  const submit = (e: FormEvent) => { e.preventDefault(); save.mutate(); };
  return (
    <form onSubmit={submit} className="tw-overflow-hidden tw-rounded-2xl tw-border tw-bg-white tw-shadow-sm">
      <div className="tw-bg-[#0B8FAC] tw-py-2 tw-text-center tw-font-medium tw-text-white">{t('Manage Profile')}</div>
      <div className="tw-space-y-4 tw-p-5">
        <div className="tw-flex tw-items-center tw-gap-4">
          <div className="tw-flex tw-h-20 tw-w-20 tw-items-center tw-justify-center tw-overflow-hidden tw-rounded-full tw-bg-[#D2EBE7] tw-text-[#0B8FAC]">{f.photo ? <img src={f.photo} alt="" className="tw-h-full tw-w-full tw-object-cover" /> : <UserRound size={40} aria-hidden />}</div>
          {picker}<Btn k="o" onClick={openPicker}><Camera size={16} aria-hidden />{t('Change picture')}</Btn>
        </div>
        <Row id="p-name" label={pick('Full name', 'الاسم')} required><input id="p-name" className={INPUT} value={f.name} onChange={set('name')} /></Row>
        <Row id="p-email" label={t('Email')} required><input id="p-email" className={INPUT} value={p.email} readOnly /></Row>
        <Row id="p-phone" label={t('Mobile number')} required>
          <div className="tw-flex tw-items-center tw-gap-2 tw-rounded-xl tw-border tw-p-1">
            <span className="tw-flex tw-items-center tw-gap-1 tw-rounded-lg tw-bg-[#F8FAFC] tw-px-2 tw-py-1.5 tw-text-xs"><span className="tw-flex tw-h-3 tw-w-5 tw-flex-col tw-overflow-hidden tw-rounded-sm" aria-hidden><span className="tw-flex-1 tw-bg-[#CE1126]" /><span className="tw-flex-1 tw-bg-white" /><span className="tw-flex-1 tw-bg-[#222]" /></span>+20<ChevronDown size={12} aria-hidden /></span>
            <input id="p-phone" type="tel" autoComplete="tel" className="tw-min-w-0 tw-flex-1 !tw-border-0 tw-bg-transparent tw-p-1.5 tw-text-sm tw-outline-none" value={f.phone} onChange={set('phone')} />
          </div>
          {!phoneOk && <div className="tw-mt-1 tw-text-xs tw-text-[#E0575B]">{t('Enter a valid phone number')}</div>}
        </Row>
        <Row id="p-dob" label={t('Date of birth')}><div className="tw-flex tw-items-center tw-gap-3"><input id="p-dob" type="date" className={INPUT} value={f.dob} onChange={set('dob')} /><span className="tw-shrink-0 tw-text-sm tw-text-slate-500">{f.dob ? ageOf(f.dob) : '—'} {t('years')}</span></div></Row>
        <Row id="p-area" label={t('Area')}><select id="p-area" className={INPUT} value={f.area} onChange={set('area')}><option value="">{t('Select area')}</option>{AREAS.map(([en, ar]) => <option key={en} value={en}>{pick(en, ar)}</option>)}</select></Row>
        <Row id="p-blood" label={t('Blood type')}><select id="p-blood" className={INPUT} value={f.bloodType} onChange={set('bloodType')}><option value="">{t('Select')}</option>{BLOOD.map((b) => <option key={b}>{b}</option>)}</select></Row>
        <Row id="p-all" label={t('Allergies')}><input id="p-all" className={INPUT} placeholder={t('Separate with commas')} value={f.allergies} onChange={set('allergies')} /></Row>
        <Row id="p-chr" label={t('Chronic conditions')}><input id="p-chr" className={INPUT} placeholder={t('Separate with commas')} value={f.chronic} onChange={set('chronic')} /></Row>
        <ErrorNote error={photoError ?? save.error} />
        <div className="tw-flex tw-justify-end tw-gap-2"><Btn k="o" onClick={() => void navigate('/')}>{t('Cancel')}</Btn><Btn type="submit" disabled={!f.name.trim() || !phoneOk || save.isPending}>{t('Save')}</Btn></div>
      </div>
    </form>
  );
}

function VisitHistory({ p }: { p: PatientRecord }) {
  const { t, pick, date } = useLang();
  const names = useNames();
  const doctors = useDoctors().data;
  const q = useQuery({ queryKey: ['visits', 'mine'], queryFn: () => recordsService.visits() });
  const [open, setOpen] = useState<Visit | null>(null);
  return (
    <div className="tw-space-y-3">
      <Load q={q}>
        {(list) => <>{list.map((v) => (
          <Card key={v.id} cls="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3">
            <div className="tw-space-y-0.5 tw-text-sm">
              <div className="tw-font-medium">{date(v.date)}</div>
              <div>{names.doctor(v.doctorId)} · <span className="tw-text-slate-500">{names.specialty(v.specialtyKey ?? doctors?.find((d) => d.id === v.doctorId)?.specialtyKey ?? null)}</span></div>
              <div className="tw-text-slate-500">{t('Diagnosis: ')}{pick(v.diagnosisEn, v.diagnosisAr)}</div>
            </div>
            <Btn k="o" onClick={() => setOpen(v)}><FileText size={16} aria-hidden />{t('View Prescription')}</Btn>
          </Card>
        ))}</>}
      </Load>
      {open && (
        <Overlay label={t('View Prescription')} onClose={() => setOpen(null)} className="tw-z-50 tw-items-start tw-overflow-y-auto tw-bg-black/50 tw-p-4">
          <div className="tw-mb-8 tw-mt-12 tw-w-full tw-max-w-xl">
            <div className="tw-mb-2 tw-flex tw-justify-end"><button type="button" aria-label={t('Close')} onClick={() => setOpen(null)} className="tw-rounded-full tw-bg-white tw-p-2 tw-text-[#444444]"><X size={18} /></button></div>
            <Prescription visit={open} name={pick(p.nameEn, p.nameAr)} dob={p.dob} printable />
          </div>
        </Overlay>
      )}
    </div>
  );
}

function Documents() {
  const { t } = useLang();
  const qc = useQueryClient();
  const q = useQuery({ queryKey: ['documents', 'mine'], queryFn: () => recordsService.documents() });
  // Kept for the patient only. Sending a file to a doctor is on the uploads page.
  const add = useMutation({
    mutationFn: async (files: File[]) => { for (const f of files) await recordsService.upload(f, { kind: 'document' }); },
    onSettled: () => qc.invalidateQueries({ queryKey: ['documents', 'mine'] }),
  });
  const [picker, openPicker] = useFilePicker('image/jpeg,image/png,image/webp,application/pdf', (files) => add.mutate(files), true);
  return (
    <div className="tw-space-y-4">
      {picker}<Btn disabled={add.isPending} onClick={openPicker}><Upload size={16} aria-hidden />{t('Upload images or PDFs')}</Btn>
      <ErrorNote error={add.error} />
      <Load q={q}>{(docs) => <div className="tw-grid tw-grid-cols-2 tw-gap-3 md:tw-grid-cols-4">{docs.map((d) => <DocTile key={d.id} a={d.attachment} />)}</div>}</Load>
    </div>
  );
}

export function ProfilePage() {
  const { t, lang } = useLang();
  const q = useProfile();
  const [tab, setTab] = useState(0);
  const tabs = [t('Personal Info'), t('Medical History'), t('Labs & Radiology')];
  return (
    <Page name={t('My Profile')}>
      <div className="tw-mx-auto tw-max-w-3xl tw-space-y-4">
        <div className="tw-grid tw-grid-cols-3 tw-gap-1 tw-rounded-full tw-bg-[#D2EBE7] tw-p-1 tw-text-[#444444]">{tabs.map((x, i) => <button key={x} type="button" aria-pressed={tab === i} onClick={() => setTab(i)} className={`tw-rounded-full tw-py-2 tw-text-sm ${tab === i ? 'tw-bg-[#0B8FAC] tw-text-white' : ''}`}>{x}</button>)}</div>
        <Load q={q}>{(p) => (tab === 0 ? <PersonalInfo key={lang} p={p} /> : tab === 1 ? <VisitHistory p={p} /> : <Documents />)}</Load>
      </div>
    </Page>
  );
}

export function InsurancePage() {
  const { t, pick } = useLang();
  const q = useProfile();
  return (
    <Page name={t('My Medical Insurance')}>
      <div className="tw-mx-auto tw-max-w-md tw-space-y-3">
        <Card cls="tw-space-y-3">
          <div className="tw-flex tw-items-center tw-gap-3"><span className="tw-flex tw-h-12 tw-w-12 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#D2EBE7] tw-text-[#0B8FAC]"><ShieldPlus size={24} aria-hidden /></span><div><div className="tw-font-medium">{t('My Medical Insurance')}</div><div className="tw-text-xs tw-text-slate-500">{t('Policy details on file')}</div></div></div>
          <Load q={q}>
            {({ insurance: i }) => !i ? <Muted>{t('No insurance on file. Contact the clinic to add it.')}</Muted> : (
              <>
                {[[t('Provider'), pick(i.providerEn, i.providerAr)], [t('Policy number'), i.policyNumber], [t('Coverage'), t('Outpatient {{n}}%', { n: i.coveragePercent })], [t('Valid until'), i.validUntil.split('-').reverse().join('/')]].map(([k, v]) => <div key={k} className="tw-flex tw-justify-between tw-border-t tw-pt-2 tw-text-sm"><span className="tw-text-slate-500">{k}</span><span>{v}</span></div>)}
                <Tag c="tw-bg-[#2FB67C]/20">{pick('Active', 'فعّالة')}</Tag>
                <Btn k="o" cls="tw-w-full" onClick={() => toast(t('Update request sent'))}>{t('Request update')}</Btn>
              </>
            )}
          </Load>
        </Card>
      </div>
    </Page>
  );
}
