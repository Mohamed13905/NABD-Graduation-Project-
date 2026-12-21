import { api, type AdminDoctor, type AdminSpecialty, type Branch, type ClinicSettings, type DayStats, type DoctorHours, type DoctorInput, type SpecialtyModule } from '../api';
import { fromServerDoctor, type ServerDoctor } from './catalogueService';
import { request, usesServer } from './http';

/** A new doctor also needs the email their invitation goes to. */
export type DoctorSave = DoctorInput & { id?: string; email?: string };

/**
 * Clinic administration: branding, specialties, branches, doctors with their hours, reports and Power BI.
 * Lists include inactive items, which patients do not see.
 */
export interface AdminService {
  saveClinic(c: ClinicSettings): Promise<ClinicSettings>;
  specialties(): Promise<AdminSpecialty[]>;
  saveSpecialty(s: AdminSpecialty, isNew: boolean): Promise<AdminSpecialty>;
  branches(): Promise<Branch[]>;
  saveBranch(b: Omit<Branch, 'id'> & { id?: string }): Promise<Branch>;
  doctors(): Promise<AdminDoctor[]>;
  saveDoctor(d: DoctorSave): Promise<void>;
  addHours(doctorId: string, h: Omit<DoctorHours, 'id'>): Promise<void>;
  removeHours(doctorId: string, hoursId: string): Promise<void>;
  stats(from: string, to: string): Promise<DayStats[]>;
  powerBi(): Promise<string>;
  setPowerBi(url: string): Promise<void>;
}

/** The fields a doctor's form edits, taken from a saved doctor. */
export const doctorInput = (d: AdminDoctor): DoctorInput => ({
  nameEn: d.nameEn, nameAr: d.nameAr, titleEn: d.titleEn, titleAr: d.titleAr, bioEn: d.bioEn, bioAr: d.bioAr,
  years: d.years, fee: d.fee, specialtyKeys: d.specialtyKeys, isActive: d.isActive,
});

export const mockAdmin: AdminService = {
  saveClinic: (c) => api.saveClinic(c),
  specialties: () => api.specialties(),
  saveSpecialty: async (s, isNew) => api.saveSpecialty(s, isNew),
  branches: () => api.branches(),
  saveBranch: (b) => api.saveBranch(b),
  doctors: () => api.adminDoctors(),
  // The demo sends no invitation, so the email is not used.
  saveDoctor: async (d) => { await api.saveDoctor({ ...d, email: undefined } as DoctorInput & { id?: string }); },
  addHours: (doctorId, h) => api.addHours(doctorId, h),
  removeHours: (doctorId, hoursId) => api.removeHours(doctorId, hoursId),
  stats: (from, to) => api.stats(from, to),
  powerBi: () => api.powerBiUrl(),
  setPowerBi: (url) => api.setPowerBiUrl(url),
};

// ---- Server shapes. See docs/contracts/api.md ----

const DAYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

interface ServerSpecialty {
  specialty: { key: string; nameEn: string; nameAr: string; descriptionEn: string; descriptionAr: string; icon: string; module: SpecialtyModule; isActive: boolean; isBookable: boolean; aiEnabled: boolean };
  qdrantCollectionName?: string | null;
}
interface ServerHours { id: string; branchId: string; day: string; startTime: string; endTime: string; slotMinutes: number }
type ServerAdminDoctor = Omit<ServerDoctor, 'schedules'> & { schedules: ServerHours[] };

const fromServerSpecialty = ({ specialty: s, qdrantCollectionName }: ServerSpecialty): AdminSpecialty => ({ ...s, qdrantCollectionName: qdrantCollectionName ?? undefined });

/** Times arrive as 09:00:00; the forms use 09:00. */
const hhmm = (t: string) => t.slice(0, 5);

export const fromServerAdminDoctor = (d: ServerAdminDoctor): AdminDoctor => ({
  ...fromServerDoctor(d),
  specialtyKeys: d.specialtyKeys,
  hours: d.schedules.map((h) => ({ id: h.id, branchId: h.branchId, day: DAYS.indexOf(h.day), startTime: hhmm(h.startTime), endTime: hhmm(h.endTime), slotMinutes: h.slotMinutes })),
});

const json = (method: string, body: unknown) => ({ method, body: JSON.stringify(body) });

/** Empty text is sent as none, so the other language is used for both. */
const orNull = (s?: string) => (s?.trim() ? s.trim() : null);

export const httpAdmin: AdminService = {
  saveClinic: async (c) => {
    const saved = await request<ClinicSettings & { logoUrl?: string | null }>('/admin/clinic', json('PUT', { ...c, logoUrl: orNull(c.logoUrl), nameEn: orNull(c.nameEn), nameAr: orNull(c.nameAr) }));
    return { ...saved, logoUrl: saved.logoUrl ?? undefined };
  },
  specialties: async () => (await request<ServerSpecialty[]>('/admin/specialties')).map(fromServerSpecialty),
  saveSpecialty: async (s, isNew) => {
    const details = {
      nameEn: orNull(s.nameEn), nameAr: orNull(s.nameAr), descriptionEn: orNull(s.descriptionEn), descriptionAr: orNull(s.descriptionAr), icon: s.icon,
      module: s.module, isActive: s.isActive, isBookable: s.isBookable, aiEnabled: s.aiEnabled, qdrantCollectionName: orNull(s.qdrantCollectionName), ragConfigurationKey: null,
    };
    const saved = isNew
      ? await request<ServerSpecialty>('/admin/specialties', json('POST', { key: s.key, details }))
      : await request<ServerSpecialty>(`/admin/specialties/${encodeURIComponent(s.key)}`, json('PUT', details));
    return fromServerSpecialty(saved);
  },
  branches: () => request<Branch[]>('/admin/branches'),
  saveBranch: ({ id, ...b }) => {
    const body = { ...b, nameEn: orNull(b.nameEn), nameAr: orNull(b.nameAr), addressEn: orNull(b.addressEn), addressAr: orNull(b.addressAr) };
    return request<Branch>(id ? `/admin/branches/${id}` : '/admin/branches', json(id ? 'PUT' : 'POST', body));
  },
  doctors: async () => (await request<ServerAdminDoctor[]>('/admin/doctors')).map(fromServerAdminDoctor),
  saveDoctor: async ({ id, email, ...d }) => {
    const details = { ...d, nameEn: orNull(d.nameEn), nameAr: orNull(d.nameAr), titleEn: orNull(d.titleEn), titleAr: orNull(d.titleAr), bioEn: orNull(d.bioEn), bioAr: orNull(d.bioAr) };
    await (id ? request(`/admin/doctors/${id}`, json('PUT', details)) : request('/admin/doctors', json('POST', { email: email?.trim(), details })));
  },
  addHours: async (doctorId, h) => {
    await request(`/admin/doctors/${doctorId}/schedules`, json('POST', { branchId: h.branchId, day: DAYS[h.day], startTime: h.startTime, endTime: h.endTime, slotMinutes: h.slotMinutes }));
  },
  removeHours: async (doctorId, hoursId) => { await request(`/admin/doctors/${doctorId}/schedules/${hoursId}`, { method: 'DELETE' }); },
  stats: (from, to) => request<DayStats[]>(`/admin/stats?from=${from}&to=${to}`),
  powerBi: async () => (await request<{ url?: string | null }>('/admin/power-bi')).url ?? '',
  setPowerBi: async (url) => { await request('/admin/power-bi', json('PUT', { url: url || null })); },
};

const pick = (): AdminService => (usesServer() ? httpAdmin : mockAdmin);

export const adminService: AdminService = {
  saveClinic: (c) => pick().saveClinic(c),
  specialties: () => pick().specialties(),
  saveSpecialty: (s, isNew) => pick().saveSpecialty(s, isNew),
  branches: () => pick().branches(),
  saveBranch: (b) => pick().saveBranch(b),
  doctors: () => pick().doctors(),
  saveDoctor: (d) => pick().saveDoctor(d),
  addHours: (doctorId, h) => pick().addHours(doctorId, h),
  removeHours: (doctorId, hoursId) => pick().removeHours(doctorId, hoursId),
  stats: (from, to) => pick().stats(from, to),
  powerBi: () => pick().powerBi(),
  setPowerBi: (url) => pick().setPowerBi(url),
};
