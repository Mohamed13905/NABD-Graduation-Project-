import { HeartPulse } from 'lucide-react';
import { useLang } from '../i18n';
import { useClinic } from './catalogue';

/** Names the platform's own clinic is created with. Those keep the original short NABD mark. */
const PLATFORM_NAMES = ['NABD Clinic', 'NABD Medical Center'];

/** The clinic's name for the header and footer, and whether the clinic chose its own. */
export function useBrandName(): { name: string; own: boolean } {
  const { t, pick } = useLang();
  const clinic = useClinic().data;
  if (!clinic || PLATFORM_NAMES.includes(clinic.nameEn)) return { name: t('NABD'), own: false };
  return { name: pick(clinic.nameEn, clinic.nameAr), own: true };
}

/** The clinic's logo, or the NABD heartbeat when it has none. */
export function BrandIcon({ size }: { size: number }) {
  const logo = useClinic().data?.logoUrl;
  return logo ? <img src={logo} alt="" width={size} height={size} referrerPolicy="no-referrer" className="tw-rounded-full tw-bg-white tw-object-cover" /> : <HeartPulse size={size} aria-hidden />;
}
