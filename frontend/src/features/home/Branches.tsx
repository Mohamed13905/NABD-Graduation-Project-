import { Clock, MapPin, MessageCircle, Navigation, Phone } from 'lucide-react';
import { useState } from 'react';
import type { Branch } from '../../api';
import { Unavailable } from '../../components/ui';
import { useLang } from '../../i18n';
import { telHref, whatsappHref } from '../auth/validation';

const PINS = [[20, 40], [62, 26], [45, 64], [78, 72]];
const mapHref = (b: Branch) => `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(`${b.addressEn} NABD ${b.nameEn}`)}`;

export function Branches({ list }: { list: Branch[] }) {
  const { t, pick } = useLang();
  const [branch, setBranch] = useState(0);
  return (
    <div className="tw-grid tw-gap-8 md:tw-grid-cols-2">
      <div className="tw-space-y-4 tw-rounded-2xl tw-bg-white tw-p-6 tw-shadow-md">
        <div className="tw-flex tw-items-center tw-gap-3"><span className="tw-flex tw-h-11 tw-w-11 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#D2EBE7] tw-text-[#0B8FAC]"><Clock size={20} aria-hidden /></span><div><div className="tw-font-medium">{t('Working Hours')}</div><div className="tw-text-sm tw-text-slate-500">{t('Sat–Thu: 10 AM – 10 PM | Fri: Closed')}</div></div></div>
        {list.map((b, i) => (
          <div key={b.id} onClick={() => setBranch(i)} className={`tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2 tw-rounded-xl tw-border-t tw-pt-3 tw-text-sm ${branch === i ? 'tw-bg-[#D2EBE7]/60 tw-ring-1 tw-ring-[#0B8FAC]' : ''}`}>
            <div><div className="tw-font-medium">{pick(b.nameEn, b.nameAr)} {!b.isActive && <Unavailable />}</div><div className="tw-text-xs tw-text-slate-500">{pick(b.addressEn, b.addressAr)}</div></div>
            <div className="tw-flex tw-gap-2">
              <a href={telHref(b.phone)} className="tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-white tw-px-3 tw-py-1.5 tw-text-xs tw-text-[#0B8FAC] tw-ring-1 tw-ring-[#0B8FAC]"><Phone size={14} aria-hidden />{t('Call')}</a>
              <a target="_blank" rel="noopener noreferrer" href={whatsappHref(b.phone, t('Hello NABD Clinic, I would like to ask about an appointment.'))} className="tw-inline-flex tw-items-center tw-gap-1 tw-rounded-full tw-bg-[#2FB67C] tw-px-3 tw-py-1.5 tw-text-xs tw-text-white"><MessageCircle size={14} aria-hidden />WhatsApp</a>
            </div>
          </div>
        ))}
        <a target="_blank" rel="noopener noreferrer" href={list[branch] && mapHref(list[branch])} className="tw-flex tw-w-full tw-items-center tw-justify-center tw-gap-2 tw-rounded-full tw-bg-[#0B8FAC] tw-px-5 tw-py-2.5 tw-text-sm tw-text-white"><Navigation size={16} aria-hidden />{t('Get Directions')}</a>
      </div>
      <div className="tw-relative tw-min-h-[380px] tw-overflow-hidden tw-rounded-2xl tw-bg-[#D2EBE7] tw-shadow-md" style={{ backgroundImage: 'linear-gradient(#ffffff80 1px,transparent 1px),linear-gradient(90deg,#ffffff80 1px,transparent 1px)', backgroundSize: '44px 44px' }}>
        <div className="tw-absolute tw-start-3 tw-top-3 tw-rounded-full tw-bg-white tw-px-3 tw-py-1 tw-text-xs tw-text-slate-500">{t('Map placeholder – embed Google Maps here')}</div>
        {list.slice(0, PINS.length).map((b, i) => (
          <a key={b.id} target="_blank" rel="noopener noreferrer" href={mapHref(b)} onClick={() => setBranch(i)} className={`tw-absolute tw-flex tw-flex-col tw-items-center ${branch === i ? 'tw-scale-110 tw-text-[#E0575B]' : 'tw-text-[#0B8FAC]'}`} style={{ left: `${PINS[i][0]}%`, top: `${PINS[i][1]}%` }}>
            <MapPin size={32} aria-hidden /><span className="tw-rounded-full tw-bg-white tw-px-2 tw-text-[10px] tw-text-[#444444] tw-shadow">{pick(b.nameEn, b.nameAr)}</span>
          </a>
        ))}
      </div>
    </div>
  );
}
