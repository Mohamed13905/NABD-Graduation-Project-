import { useMutation, useQuery } from '@tanstack/react-query';
import { Plus, Star, Trash2, UserRound } from 'lucide-react';
import { useState, type FormEvent, type ReactNode } from 'react';
import type { AdminDoctor, AdminSpecialty, Branch, DoctorHours, SpecialtyModule } from '../../api';
import { AiBadge } from '../../components/AiBadge';
import { hasRagChat } from '../../components/catalogue';
import { gradient, ratingOf } from '../../components/demoContent';
import { ICON_NAMES, SpecialtyIcon } from '../../components/icons';
import { Btn, Card, ErrorNote, Load, Muted, Toggle } from '../../components/ui';
import { useLang } from '../../i18n';
import { adminService, doctorInput, type DoctorSave } from '../../services/adminService';
import { Check, dayName, Field, INPUT, TextPair, useCatalogueRefresh } from './forms';

const SMALL = '!tw-px-3 !tw-py-1.5 tw-text-xs';

const useAdminSpecialties = () => useQuery({ queryKey: ['admin-specialties'], queryFn: adminService.specialties });
const useAdminBranches = () => useQuery({ queryKey: ['admin-branches'], queryFn: adminService.branches });

function Switch({ name, on, onChange }: { name: string; on: boolean; onChange: (v: boolean) => void }) {
  const { t } = useLang();
  return <span className="tw-inline-flex tw-items-center tw-gap-2"><span className="tw-text-xs">{on ? t('Active') : t('Inactive')}</span><Toggle label={`${t('Active')}: ${name}`} checked={on} onChange={onChange} /></span>;
}

/** A form shown in place of a list row, with save and cancel. */
function EditCard({ title, error, busy, onSubmit, onCancel, children }: { title: string; error: unknown; busy: boolean; onSubmit: () => void; onCancel: () => void; children: ReactNode }) {
  const { t } = useLang();
  const submit = (e: FormEvent) => { e.preventDefault(); onSubmit(); };
  return (
    <form onSubmit={submit} className="tw-space-y-3 tw-rounded-xl tw-border tw-border-brand2 tw-p-3">
      <div className="tw-font-medium">{title}</div>
      {children}
      <ErrorNote error={error} />
      <div className="tw-flex tw-gap-2"><Btn type="submit" disabled={busy}>{t('Save')}</Btn><Btn k="o" onClick={onCancel}>{t('Cancel')}</Btn></div>
    </form>
  );
}

// ---- Doctors ----

const BLANK_DOCTOR: DoctorSave = { email: '', nameEn: '', nameAr: '', titleEn: '', titleAr: '', bioEn: '', bioAr: '', years: 1, fee: 0, specialtyKeys: [], isActive: true };

function DoctorForm({ doctor, onDone }: { doctor: AdminDoctor | null; onDone: (saved: boolean) => void }) {
  const { t, pick } = useLang();
  const refresh = useCatalogueRefresh();
  const specialties = useAdminSpecialties().data ?? [];
  const [f, setF] = useState<DoctorSave>(doctor ? { ...doctorInput(doctor), id: doctor.id } : BLANK_DOCTOR);
  const save = useMutation({ mutationFn: () => adminService.saveDoctor(f), onSuccess: async () => { await refresh(); onDone(true); } });
  const set = (changes: Partial<DoctorSave>) => setF({ ...f, ...changes });
  const toggle = (key: string, on: boolean) => set({ specialtyKeys: on ? [...f.specialtyKeys, key] : f.specialtyKeys.filter((k) => k !== key) });
  return (
    <EditCard title={doctor ? t('Edit doctor') : t('Invite a doctor')} error={save.error} busy={save.isPending} onSubmit={() => save.mutate()} onCancel={() => onDone(false)}>
      {!doctor && <Field label={t('Email for the invitation')}><input type="email" dir="ltr" required value={f.email} onChange={(e) => set({ email: e.target.value })} className={INPUT} /></Field>}
      <TextPair label={t('Name')} en={f.nameEn} ar={f.nameAr} onChange={(nameEn, nameAr) => set({ nameEn, nameAr })} />
      <TextPair label={t('Job title')} en={f.titleEn} ar={f.titleAr} onChange={(titleEn, titleAr) => set({ titleEn, titleAr })} />
      <TextPair label={t('About the doctor')} rows={2} en={f.bioEn} ar={f.bioAr} onChange={(bioEn, bioAr) => set({ bioEn, bioAr })} />
      <div className="tw-grid tw-gap-2 md:tw-grid-cols-2">
        <Field label={t('Years of experience')}><input type="number" min={0} max={70} value={f.years} onChange={(e) => set({ years: Number(e.target.value) })} className={INPUT} /></Field>
        <Field label={t('Consultation fee')}><input type="number" min={0} step="any" value={f.fee} onChange={(e) => set({ fee: Number(e.target.value) })} className={INPUT} /></Field>
      </div>
      <fieldset className="tw-space-y-1"><legend className="tw-text-xs tw-text-slate-500">{t('Specialties')}</legend><div className="tw-flex tw-flex-wrap tw-gap-3">{specialties.map((s) => <Check key={s.key} label={pick(s.nameEn, s.nameAr)} checked={f.specialtyKeys.includes(s.key)} onChange={(on) => toggle(s.key, on)} />)}</div></fieldset>
      <Check label={t('Active')} checked={f.isActive} onChange={(isActive) => set({ isActive })} />
    </EditCard>
  );
}

const NEW_HOURS = { branchId: '', day: 0, startTime: '09:00', endTime: '17:00', slotMinutes: 30 };

/** Weekly hours. A doctor with none cannot be booked. */
function Hours({ doctor }: { doctor: AdminDoctor }) {
  const { t, pick, lang } = useLang();
  const refresh = useCatalogueRefresh();
  const branches = useAdminBranches().data ?? [];
  const [h, setH] = useState<Omit<DoctorHours, 'id'>>(NEW_HOURS);
  const branchId = h.branchId || branches[0]?.id || '';
  const add = useMutation({ mutationFn: () => adminService.addHours(doctor.id, { ...h, branchId }), onSuccess: refresh });
  const remove = useMutation({ mutationFn: (id: string) => adminService.removeHours(doctor.id, id), onSuccess: refresh });
  const branch = (id: string) => { const b = branches.find((x) => x.id === id); return b ? pick(b.nameEn, b.nameAr) : ''; };
  const submit = (e: FormEvent) => { e.preventDefault(); add.mutate(); };
  return (
    <div className="tw-space-y-2 tw-rounded-xl tw-bg-[#F8FAFC] tw-p-3 tw-text-sm">
      <div className="tw-font-medium">{t('Working hours')}</div>
      {doctor.hours.length === 0 && <Muted>{t('No hours yet. Patients cannot book this doctor.')}</Muted>}
      {doctor.hours.map((x) => (
        <div key={x.id} className="tw-flex tw-items-center tw-justify-between tw-gap-2">
          <span>{dayName(x.day, lang)} · <span dir="ltr">{x.startTime}–{x.endTime}</span> · {branch(x.branchId)}</span>
          <button type="button" aria-label={`${t('Remove')} ${dayName(x.day, lang)}`} onClick={() => remove.mutate(x.id)} className="tw-text-[#E0575B]"><Trash2 size={16} aria-hidden /></button>
        </div>
      ))}
      <form onSubmit={submit} className="tw-flex tw-flex-wrap tw-items-end tw-gap-2">
        <Field label={t('Day')}><select value={h.day} onChange={(e) => setH({ ...h, day: Number(e.target.value) })} className={INPUT}>{[0, 1, 2, 3, 4, 5, 6].map((d) => <option key={d} value={d}>{dayName(d, lang)}</option>)}</select></Field>
        <Field label={t('Branch')}><select value={branchId} onChange={(e) => setH({ ...h, branchId: e.target.value })} className={INPUT}>{branches.map((b) => <option key={b.id} value={b.id}>{pick(b.nameEn, b.nameAr)}</option>)}</select></Field>
        <Field label={t('From')}><input type="time" value={h.startTime} onChange={(e) => setH({ ...h, startTime: e.target.value })} className={INPUT} /></Field>
        <Field label={t('To')}><input type="time" value={h.endTime} onChange={(e) => setH({ ...h, endTime: e.target.value })} className={INPUT} /></Field>
        <Field label={t('Minutes per visit')}><input type="number" min={5} max={240} value={h.slotMinutes} onChange={(e) => setH({ ...h, slotMinutes: Number(e.target.value) })} className={`${INPUT} tw-w-24`} /></Field>
        <Btn type="submit" k="ob" cls={SMALL} disabled={add.isPending || !branchId}><Plus size={14} aria-hidden />{t('Add hours')}</Btn>
      </form>
      <ErrorNote error={add.error ?? remove.error} />
    </div>
  );
}

export function DoctorsTable() {
  const { t, pick } = useLang();
  const refresh = useCatalogueRefresh();
  const specialties = useAdminSpecialties().data ?? [];
  const q = useQuery({ queryKey: ['admin-doctors'], queryFn: adminService.doctors });
  const [editing, setEditing] = useState<string | null>(null);
  const [invited, setInvited] = useState(false);
  const set = useMutation({ mutationFn: (d: AdminDoctor) => adminService.saveDoctor({ ...doctorInput(d), id: d.id, isActive: !d.isActive }), onSuccess: refresh });
  const specialtyNames = (d: AdminDoctor) => d.specialtyKeys.map((k) => { const s = specialties.find((x) => x.key === k); return s ? pick(s.nameEn, s.nameAr) : k; }).join('، ');
  return (
    <Card cls="tw-overflow-x-auto tw-space-y-2">
      <div className="tw-flex tw-items-center tw-justify-between"><div className="tw-font-medium">{t('Doctors')}</div>{editing !== 'new' && <Btn k="ob" cls={SMALL} onClick={() => { setEditing('new'); setInvited(false); }}><Plus size={14} aria-hidden />{t('Invite a doctor')}</Btn>}</div>
      {editing === 'new' && <DoctorForm doctor={null} onDone={(ok) => { setEditing(null); setInvited(ok); }} />}
      {invited && <div role="status" className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-2 tw-text-sm">{t('The doctor was added. They get an email to set their password. Add their working hours so patients can book.')}</div>}
      <ErrorNote error={set.error} />
      <Load q={q}>
        {(list) => (
          <table className="tw-w-full tw-text-sm"><tbody>{list.map((d, i) => {
            const name = pick(d.nameEn, d.nameAr);
            const rating = ratingOf(d.id);
            if (editing === d.id) return <tr key={d.id}><td colSpan={5} className="tw-space-y-2 tw-py-3"><DoctorForm doctor={d} onDone={() => setEditing(null)} /><Hours doctor={d} /></td></tr>;
            return (
              <tr key={d.id} className="tw-border-t">
                <td className="tw-py-3"><span className={`tw-flex tw-h-11 tw-w-11 tw-items-center tw-justify-center tw-rounded-full tw-bg-gradient-to-br tw-text-white ${gradient(i)}`}><UserRound size={22} aria-hidden /></span></td>
                <td><div className="tw-font-medium">{name}</div><div className="tw-text-xs tw-text-slate-500">{specialtyNames(d)}{d.hours.length === 0 && ` · ${t('No hours yet')}`}</div></td>
                <td className="tw-text-[#F2A93B]">{rating && <span className="tw-flex tw-items-center tw-gap-1"><Star size={14} fill="currentColor" aria-hidden />{rating}</span>}</td>
                <td><Btn k="ob" cls={SMALL} onClick={() => setEditing(d.id)}>{t('Edit')}</Btn></td>
                <td className="tw-text-end"><Switch name={name} on={d.isActive} onChange={() => set.mutate(d)} /></td>
              </tr>
            );
          })}</tbody></table>
        )}
      </Load>
      <div className="tw-pt-2 tw-text-xs tw-text-slate-500">{t('Inactive doctors show “Unavailable” in the patient booking flow.')}</div>
    </Card>
  );
}

// ---- Branches ----

const BLANK_BRANCH: Omit<Branch, 'id'> = { nameEn: '', nameAr: '', addressEn: '', addressAr: '', phone: '', isActive: true };

function BranchForm({ branch, onDone }: { branch: Branch | null; onDone: () => void }) {
  const { t } = useLang();
  const refresh = useCatalogueRefresh();
  const [f, setF] = useState<Omit<Branch, 'id'> & { id?: string }>(branch ?? BLANK_BRANCH);
  const save = useMutation({ mutationFn: () => adminService.saveBranch(f), onSuccess: async () => { await refresh(); onDone(); } });
  return (
    <EditCard title={branch ? t('Edit branch') : t('Add a branch')} error={save.error} busy={save.isPending} onSubmit={() => save.mutate()} onCancel={onDone}>
      <TextPair label={t('Name')} en={f.nameEn} ar={f.nameAr} onChange={(nameEn, nameAr) => setF({ ...f, nameEn, nameAr })} />
      <TextPair label={t('Address')} en={f.addressEn} ar={f.addressAr} onChange={(addressEn, addressAr) => setF({ ...f, addressEn, addressAr })} />
      <Field label={t('Phone')}><input type="tel" dir="ltr" required value={f.phone} onChange={(e) => setF({ ...f, phone: e.target.value })} className={INPUT} /></Field>
      <Check label={t('Active')} checked={f.isActive} onChange={(isActive) => setF({ ...f, isActive })} />
    </EditCard>
  );
}

function Branches() {
  const { t, pick } = useLang();
  const refresh = useCatalogueRefresh();
  const [editing, setEditing] = useState<string | null>(null);
  const set = useMutation({ mutationFn: (b: Branch) => adminService.saveBranch({ ...b, isActive: !b.isActive }), onSuccess: refresh });
  const row = 'tw-flex tw-items-center tw-justify-between tw-gap-2 tw-border-t tw-py-3 tw-text-sm';
  return (
    <Card cls="tw-space-y-2">
      <div className="tw-flex tw-items-center tw-justify-between"><div className="tw-font-medium">{t('Branches')}</div>{editing !== 'new' && <Btn k="ob" cls={SMALL} onClick={() => setEditing('new')}><Plus size={14} aria-hidden />{t('Add a branch')}</Btn>}</div>
      {editing === 'new' && <BranchForm branch={null} onDone={() => setEditing(null)} />}
      <ErrorNote error={set.error} />
      <Load q={useAdminBranches()}>{(list) => <>{list.map((b) => {
        const name = pick(b.nameEn, b.nameAr);
        if (editing === b.id) return <BranchForm key={b.id} branch={b} onDone={() => setEditing(null)} />;
        return <div key={b.id} className={row}><span>{name}</span><span className="tw-flex tw-items-center tw-gap-3"><Btn k="ob" cls={SMALL} onClick={() => setEditing(b.id)}>{t('Edit')}</Btn><Switch name={name} on={b.isActive} onChange={() => set.mutate(b)} /></span></div>;
      })}</>}</Load>
    </Card>
  );
}

// ---- Specialties ----

const BLANK_SPECIALTY: AdminSpecialty = {
  key: '', nameEn: '', nameAr: '', descriptionEn: '', descriptionAr: '', icon: 'Stethoscope', module: 'none', isActive: true, isBookable: true, aiEnabled: false, qdrantCollectionName: '',
};

function SpecialtyForm({ specialty, onDone }: { specialty: AdminSpecialty | null; onDone: () => void }) {
  const { t } = useLang();
  const refresh = useCatalogueRefresh();
  const [f, setF] = useState<AdminSpecialty>(specialty ?? BLANK_SPECIALTY);
  const save = useMutation({ mutationFn: () => adminService.saveSpecialty(f, !specialty), onSuccess: async () => { await refresh(); onDone(); } });
  const set = (changes: Partial<AdminSpecialty>) => setF({ ...f, ...changes });
  return (
    <EditCard title={specialty ? t('Edit specialty') : t('Add a specialty')} error={save.error} busy={save.isPending} onSubmit={() => save.mutate()} onCancel={onDone}>
      {!specialty && <Field label={t('Key (lowercase English, never changes)')}><input dir="ltr" required pattern="[a-z][a-z0-9_\-]*" placeholder="cardiology" value={f.key} onChange={(e) => set({ key: e.target.value.trim().toLowerCase() })} className={INPUT} /></Field>}
      <TextPair label={t('Name')} en={f.nameEn} ar={f.nameAr} onChange={(nameEn, nameAr) => set({ nameEn, nameAr })} />
      <TextPair label={t('Description')} rows={2} en={f.descriptionEn} ar={f.descriptionAr} onChange={(descriptionEn, descriptionAr) => set({ descriptionEn, descriptionAr })} />
      <div className="tw-grid tw-gap-2 md:tw-grid-cols-2">
        <Field label={t('Icon')}><span className="tw-flex tw-items-center tw-gap-2"><span className="tw-text-brand"><SpecialtyIcon name={f.icon} size={22} /></span><select value={f.icon} onChange={(e) => set({ icon: e.target.value })} className={INPUT}>{ICON_NAMES.map((n) => <option key={n} value={n}>{n}</option>)}</select></span></Field>
        <Field label={t('Extra screens')}><select value={f.module} onChange={(e) => set({ module: e.target.value as SpecialtyModule })} className={INPUT}><option value="none">{t('None')}</option><option value="physical_therapy">{t('Smart Physical Therapy')}</option></select></Field>
      </div>
      <div className="tw-flex tw-flex-wrap tw-gap-4">
        <Check label={t('Active')} checked={f.isActive} onChange={(isActive) => set({ isActive })} />
        <Check label={t('Open for booking')} checked={f.isBookable} onChange={(isBookable) => set({ isBookable })} />
        <Check label={t('AI chat')} checked={f.aiEnabled} onChange={(aiEnabled) => set({ aiEnabled })} />
      </div>
      {f.aiEnabled && <Field label={t('Qdrant collection for the AI')}><input dir="ltr" placeholder="nabd_cardiology" value={f.qdrantCollectionName ?? ''} onChange={(e) => set({ qdrantCollectionName: e.target.value })} className={INPUT} /></Field>}
    </EditCard>
  );
}

function Specialties() {
  const { t, pick } = useLang();
  const refresh = useCatalogueRefresh();
  const [editing, setEditing] = useState<string | null>(null);
  const set = useMutation({ mutationFn: (s: AdminSpecialty) => adminService.saveSpecialty({ ...s, isActive: !s.isActive }, false), onSuccess: refresh });
  const row = 'tw-flex tw-items-center tw-justify-between tw-gap-2 tw-border-t tw-py-3 tw-text-sm';
  return (
    <Card cls="tw-space-y-2">
      <div className="tw-flex tw-items-center tw-justify-between"><div className="tw-font-medium">{t('Specialties')}</div>{editing !== 'new' && <Btn k="ob" cls={SMALL} onClick={() => setEditing('new')}><Plus size={14} aria-hidden />{t('Add a specialty')}</Btn>}</div>
      {editing === 'new' && <SpecialtyForm specialty={null} onDone={() => setEditing(null)} />}
      <ErrorNote error={set.error} />
      <Load q={useAdminSpecialties()}>{(list) => <>{list.map((s) => {
        const name = pick(s.nameEn, s.nameAr);
        if (editing === s.key) return <SpecialtyForm key={s.key} specialty={s} onDone={() => setEditing(null)} />;
        return <div key={s.key} className={row}><span className="tw-flex tw-items-center tw-gap-2"><SpecialtyIcon name={s.icon} size={16} strokeWidth={2} />{name}{hasRagChat(s) && <AiBadge kind="rag" />}</span><span className="tw-flex tw-items-center tw-gap-3"><Btn k="ob" cls={SMALL} onClick={() => setEditing(s.key)}>{t('Edit')}</Btn><Switch name={name} on={s.isActive} onChange={() => set.mutate(s)} /></span></div>;
      })}</>}</Load>
    </Card>
  );
}

export function ClinicTables() {
  return <div className="tw-grid tw-gap-4 lg:tw-grid-cols-2"><Branches /><Specialties /></div>;
}
