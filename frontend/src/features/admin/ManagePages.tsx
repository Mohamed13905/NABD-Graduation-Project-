import { useMutation } from '@tanstack/react-query';
import { Star, UserRound } from 'lucide-react';
import { api } from '../../api';
import { useBranches, useDoctors, useNames, useSpecialties } from '../../components/catalogue';
import { gradient, ratingOf } from '../../components/demoContent';
import { SpecialtyIcon } from '../../components/icons';
import { Card, ErrorNote, Load, Toggle } from '../../components/ui';
import { useLang } from '../../i18n';

function Switch({ name, on, onChange }: { name: string; on: boolean; onChange: (v: boolean) => void }) {
  const { t } = useLang();
  return <span className="tw-inline-flex tw-items-center tw-gap-2"><span className="tw-text-xs">{on ? t('Active') : t('Inactive')}</span><Toggle label={`${t('Active')}: ${name}`} checked={on} onChange={onChange} /></span>;
}

export function DoctorsTable() {
  const { t, pick } = useLang();
  const names = useNames();
  const set = useMutation({ mutationFn: (v: { id: string; on: boolean }) => api.setDoctorActive(v.id, v.on) });
  return (
    <Card cls="tw-overflow-x-auto">
      <ErrorNote error={set.error} />
      <Load q={useDoctors()}>
        {(list) => (
          <table className="tw-w-full tw-text-sm"><tbody>{list.map((d, i) => {
            const name = pick(d.nameEn, d.nameAr);
            const rating = ratingOf(d.id);
            return (
              <tr key={d.id} className="tw-border-t">
                <td className="tw-py-3"><span className={`tw-flex tw-h-11 tw-w-11 tw-items-center tw-justify-center tw-rounded-full tw-bg-gradient-to-br tw-text-white ${gradient(i)}`}><UserRound size={22} aria-hidden /></span></td>
                <td><div className="tw-font-medium">{name}</div><div className="tw-text-xs tw-text-slate-500">{names.specialty(d.specialtyKey)}</div></td>
                <td className="tw-text-[#F2A93B]">{rating && <span className="tw-flex tw-items-center tw-gap-1"><Star size={14} fill="currentColor" aria-hidden />{rating}</span>}</td>
                <td className="tw-text-end"><Switch name={name} on={d.isActive} onChange={(on) => set.mutate({ id: d.id, on })} /></td>
              </tr>
            );
          })}</tbody></table>
        )}
      </Load>
      <div className="tw-pt-2 tw-text-xs tw-text-slate-500">{t('Inactive doctors show “Unavailable” in the patient booking flow.')}</div>
    </Card>
  );
}

export function ClinicTables() {
  const { t, pick } = useLang();
  const setSpecialty = useMutation({ mutationFn: (v: { key: string; on: boolean }) => api.updateSpecialty(v.key, { isActive: v.on }) });
  const setBranch = useMutation({ mutationFn: (v: { id: string; on: boolean }) => api.setBranchActive(v.id, v.on) });
  const row = 'tw-flex tw-items-center tw-justify-between tw-border-t tw-py-3 tw-text-sm';
  return (
    <>
      <ErrorNote error={setSpecialty.error ?? setBranch.error} />
      <div className="tw-grid tw-gap-4 md:tw-grid-cols-2">
        <Card><div className="tw-mb-2 tw-font-medium">{t('Branches')}</div><Load q={useBranches()}>{(list) => <>{list.map((b) => { const name = pick(b.nameEn, b.nameAr); return <div key={b.id} className={row}><span>{name}</span><Switch name={name} on={b.isActive} onChange={(on) => setBranch.mutate({ id: b.id, on })} /></div>; })}</>}</Load></Card>
        <Card><div className="tw-mb-2 tw-font-medium">{t('Specialties')}</div><Load q={useSpecialties()}>{(list) => <>{list.map((s) => { const name = pick(s.nameEn, s.nameAr); return <div key={s.key} className={row}><span className="tw-flex tw-items-center tw-gap-2"><SpecialtyIcon name={s.icon} size={16} strokeWidth={2} />{name}</span><Switch name={name} on={s.isActive} onChange={(on) => setSpecialty.mutate({ key: s.key, on })} /></div>; })}</>}</Load></Card>
      </div>
    </>
  );
}
