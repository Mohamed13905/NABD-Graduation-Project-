import { api, type Branch, type Doctor, type PatientRecord, type Specialty } from '../api';
import { request, usesServer } from './http';

/** The clinic's name and contact details. */
export interface Clinic { slug: string; nameEn: string; nameAr: string; contactEmail: string; contactPhone: string }

const DEMO_CLINIC: Clinic = { slug: 'nabd', nameEn: 'NABD Medical Center', nameAr: 'مركز نبض الطبي', contactEmail: 'hello@nabd.health', contactPhone: '' };

// ---- Server shapes. See docs/contracts/api.md ----

interface ServerDoctor {
  id: string; nameEn: string; nameAr: string; titleEn: string; titleAr: string; bioEn: string; bioAr: string; years: number; fee: number; currency: string;
  isActive: boolean; specialtyKeys: string[]; schedules: { day: string }[];
}

const DAYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

/** The app shows each doctor under their first specialty, on the days they have hours. */
export const fromServerDoctor = (d: ServerDoctor): Doctor => ({
  id: d.id, nameEn: d.nameEn, nameAr: d.nameAr, titleEn: d.titleEn, titleAr: d.titleAr, bioEn: d.bioEn, bioAr: d.bioAr,
  specialtyKey: d.specialtyKeys[0] ?? '', fee: d.fee, years: d.years, isActive: d.isActive,
  weekdays: [...new Set(d.schedules.map((s) => DAYS.indexOf(s.day)).filter((n) => n >= 0))].sort(),
});

export interface ServerPatient {
  id: string; nameEn: string; nameAr: string; dateOfBirth: string; gender: 'female' | 'male'; phone?: string | null; area?: string | null; bloodType?: string | null;
  allergies: string[]; chronic: string[];
  insurance?: { providerEn: string; providerAr: string; policyNumber: string; coveragePercent: number; validUntil: string } | null;
}

export const fromServerPatient = (p: ServerPatient, email: string): PatientRecord => ({
  id: p.id, nameEn: p.nameEn, nameAr: p.nameAr, email, phone: p.phone ?? '', dob: p.dateOfBirth, gender: p.gender === 'female' ? 'f' : 'm',
  area: p.area ?? '', bloodType: p.bloodType ?? '', allergies: p.allergies, chronic: p.chronic, insurance: p.insurance ?? undefined,
});

/** Clinic, specialties, branches and doctors. Anyone may read them, signed in or not. */
export const catalogueService = {
  clinic: async (): Promise<Clinic> => (usesServer() ? request<Clinic>('/clinic') : DEMO_CLINIC),
  specialties: (): Promise<Specialty[]> => (usesServer() ? request<Specialty[]>('/specialties') : api.specialties()),
  branches: (): Promise<Branch[]> => (usesServer() ? request<Branch[]>('/branches') : api.branches()),
  doctors: async (): Promise<Doctor[]> => (usesServer() ? (await request<ServerDoctor[]>('/doctors')).map(fromServerDoctor) : api.doctors()),
};

/** The signed-in patient's own profile. `email` comes from the signed-in user, because the profile has none. */
export const profileService = {
  get: async (email = ''): Promise<PatientRecord> => (usesServer() ? fromServerPatient(await request<ServerPatient>('/profile'), email) : api.profile()),
  update: async (p: PatientRecord, changes: Partial<PatientRecord>): Promise<PatientRecord> => {
    if (!usesServer()) return api.updateProfile(changes);
    const next = { ...p, ...changes };
    const saved = await request<ServerPatient>('/profile', {
      method: 'PUT',
      body: JSON.stringify({
        nameEn: next.nameEn, nameAr: next.nameAr, dateOfBirth: next.dob, phone: next.phone || null, area: next.area || null,
        bloodType: next.bloodType || null, allergies: next.allergies, chronic: next.chronic,
      }),
    });
    return fromServerPatient(saved, p.email);
  },
};
