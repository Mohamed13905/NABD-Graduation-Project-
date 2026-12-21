import { useQuery } from '@tanstack/react-query';
import { UserRound } from 'lucide-react';
import { Card, Load, Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { recordsService } from '../../services/recordsService';
import { useOpenPatient } from './PatientDrawer';

export function PatientsPage() {
  const { t, pick } = useLang();
  const open = useOpenPatient();
  const q = useQuery({ queryKey: ['patient-list'], queryFn: recordsService.patients });
  return (
    <Card>
      <h1 className="tw-mb-2 tw-font-medium">{t('Patients List')}</h1>
      <Load q={q}>
        {(list) => list.length === 0 ? <Muted>{t('No patients found.')}</Muted> : <>{list.map((p) => <button key={p.id} type="button" onClick={() => open(p.id)} className="tw-flex tw-w-full tw-items-center tw-justify-between tw-border-t tw-py-3 tw-text-start tw-text-sm hover:tw-text-[#0B8FAC]"><span className="tw-flex tw-items-center tw-gap-3"><UserRound size={18} aria-hidden />{pick(p.nameEn, p.nameAr)}</span><span className="tw-text-xs">{t('Open record')}</span></button>)}</>}
      </Load>
    </Card>
  );
}
