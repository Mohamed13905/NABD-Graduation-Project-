import { useQuery } from '@tanstack/react-query';
import { api } from '../../api';
import { useNames } from '../../components/catalogue';
import { Card, Load, Muted, Page, Tag } from '../../components/ui';
import { useLang } from '../../i18n';
import { isWaiting, PatientCaseCard } from '../triage/PatientCaseCard';
import { Prescription } from './Prescription';

export function RecordsPage() {
  const { t, pick, dayMonth } = useLang();
  const names = useNames();
  const profile = useQuery({ queryKey: ['profile'], queryFn: api.profile });
  const visits = useQuery({ queryKey: ['visits', 'mine'], queryFn: () => api.visits() });
  const cases = useQuery({ queryKey: ['my-cases'], queryFn: api.myCases });
  const p = profile.data;
  return (
    <Page name={t('Medical History & Rx')}>
      <div className="tw-grid tw-gap-4 md:tw-grid-cols-2">
        <div className="tw-space-y-3">
          <div className="tw-font-medium">{t('E-Prescriptions')}</div>
          <Load q={visits}>
            {(list) => list.length === 0
              ? <Card><Muted>{t('No prescriptions yet. They appear here once your doctor sends them.')}</Muted></Card>
              : <>{p && list.map((v) => <Prescription key={v.id} visit={v} name={pick(p.nameEn, p.nameAr)} dob={p.dob} printable />)}</>}
          </Load>
        </div>
        <Card>
          <div className="tw-mb-2 tw-font-medium">{t('Approved Lab & Radiology')}</div>
          <Load q={cases}>
            {(all) => <>{all.filter((c) => !isWaiting(c)).map((c) => (
              <div key={c.id} className="tw-space-y-2 tw-border-b tw-py-2 tw-text-sm">
                <div className="tw-flex tw-justify-between"><span>{c.titleEn ? pick(c.titleEn, c.titleAr ?? c.titleEn) : names.specialty(c.specialtyKey)} · {dayMonth(c.createdAt)}</span>{(c.state === 'Approved' || c.state === 'ApprovedWithEdits') && <Tag c="tw-bg-[#2FB67C]/20">{t('Approved')}</Tag>}</div>
                {(c.releasedText || !c.titleEn) && <PatientCaseCard c={c} />}
              </div>
            ))}</>}
          </Load>
          <div className="tw-mt-2 tw-text-xs tw-text-slate-500">{t('Items awaiting doctor review stay hidden.')}</div>
        </Card>
      </div>
    </Page>
  );
}
