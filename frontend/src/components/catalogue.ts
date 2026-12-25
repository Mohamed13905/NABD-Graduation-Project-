import { useQuery } from '@tanstack/react-query';
import type { Specialty } from '../api';
import { useAuth } from '../app/auth';
import { useLang } from '../i18n';
import { catalogueService, profileService } from '../services/catalogueService';

export const useClinic = () => useQuery({ queryKey: ['clinic'], queryFn: catalogueService.clinic, staleTime: Infinity });
export const useSpecialties = () => useQuery({ queryKey: ['specialties'], queryFn: catalogueService.specialties });
export const useDoctors = () => useQuery({ queryKey: ['doctors'], queryFn: catalogueService.doctors });
export const useBranches = () => useQuery({ queryKey: ['branches'], queryFn: catalogueService.branches });

/** Whether a specialty has its own RAG documents and chat. Physical therapy opens the exercise workspace instead of a chat. */
export const hasRagChat = (s: Specialty) => s.aiEnabled && s.module === 'none';

/** The signed-in patient's own profile. */
export function useProfile() {
  const { user } = useAuth();
  return useQuery({ queryKey: ['profile'], queryFn: () => profileService.get(user?.email) });
}

/** Looks up display names for ids and keys. */
export function useNames() {
  const { pick } = useLang();
  const specialties = useSpecialties().data;
  const doctors = useDoctors().data;
  const branches = useBranches().data;
  return {
    specialty: (key: string | null) => { const s = specialties?.find((x) => x.key === key); return s ? pick(s.nameEn, s.nameAr) : ''; },
    doctor: (id: string) => { const d = doctors?.find((x) => x.id === id); return d ? pick(d.nameEn, d.nameAr) : ''; },
    branch: (id: string) => { const b = branches?.find((x) => x.id === id); return b ? pick(b.nameEn, b.nameAr) : ''; },
  };
}
