import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect } from 'react';
import { DocTile } from '../../components/Attachment';
import { useNames, useProfile } from '../../components/catalogue';
import { Card, Load, Muted, Page, Tag } from '../../components/ui';
import { useLang } from '../../i18n';
import { recordsService } from '../../services/recordsService';
import { onNotificationCreated } from '../../services/signalrService';
import { Prescription } from './Prescription';

export function RecordsPage() {
  const { t, pick, dayMonth } = useLang();
  const names = useNames();
  const profile = useProfile();
  const qc = useQueryClient();
  const visits = useQuery({ queryKey: ['visits', 'mine'], queryFn: () => recordsService.visits() });
  const documents = useQuery({ queryKey: ['documents', 'mine'], queryFn: () => recordsService.documents() });
  // A new prescription or a doctor's comment arrives with a notification.
  useEffect(() => onNotificationCreated(() => {
    void qc.invalidateQueries({ queryKey: ['visits', 'mine'] });
    void qc.invalidateQueries({ queryKey: ['documents', 'mine'] });
  }), [qc]);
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
          <Load q={documents}>
            {(all) => <>{all.filter((d) => d.doctorComment).map((d) => (
              <div key={d.id} className="tw-space-y-2 tw-border-b tw-py-2 tw-text-sm">
                <div className="tw-flex tw-justify-between"><span>{names.specialty(d.specialtyKey ?? null)} · {dayMonth(d.reviewedAt ?? d.createdAt)}</span><Tag c="tw-bg-[#2FB67C]/20">{t('Approved')}</Tag></div>
                <div className="tw-grid tw-grid-cols-[96px_1fr] tw-items-start tw-gap-3"><DocTile a={d.attachment} small /><p className="prewrap" dir="auto">{d.doctorComment}</p></div>
              </div>
            ))}</>}
          </Load>
          <div className="tw-mt-2 tw-text-xs tw-text-slate-500">{t('Items awaiting doctor review stay hidden.')}</div>
        </Card>
      </div>
    </Page>
  );
}
