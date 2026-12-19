import { useQuery } from '@tanstack/react-query';
import { api } from '../api';
import { useLang } from '../i18n';

export const useSpecialties = () => useQuery({ queryKey: ['specialties'], queryFn: api.specialties });
export const useDoctors = () => useQuery({ queryKey: ['doctors'], queryFn: api.doctors });
export const useBranches = () => useQuery({ queryKey: ['branches'], queryFn: api.branches });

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
