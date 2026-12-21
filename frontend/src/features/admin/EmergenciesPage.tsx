import { useNames } from '../../components/catalogue';
import { Card, Load, Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { StatusBadge } from '../../components/conversationStatus';
import { useEmergencies } from '../review/EmergencyAlerts';

/** Admins follow up on response times. Medical details stay with the doctors. */
export function EmergenciesPage() {
  const { t, pick, day, time } = useLang();
  const names = useNames();
  const q = useEmergencies();
  return (
    <Card>
      <h1 className="tw-mb-2 tw-font-medium">{t('Emergencies')}</h1>
      <Load q={q}>
        {(list) => list.length === 0 ? <Muted>{t('No emergency cases.')}</Muted> : <>{list.map((c) => (
          <div key={c.conversationId} className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2 tw-border-t tw-py-3 tw-text-sm">
            <span><b>{pick(c.patientNameEn, c.patientNameAr)}</b> · {names.specialty(c.specialtyKey)}<div className="tw-text-xs tw-text-slate-500">{day(c.raisedAt)} · {time(c.raisedAt)} · {c.acknowledgedAt ? t('Answered at {{time}}', { time: time(c.acknowledgedAt) }) : t('No response yet')}</div></span>
            {c.status && <StatusBadge status={c.status} />}
          </div>
        ))}</>}
      </Load>
    </Card>
  );
}
