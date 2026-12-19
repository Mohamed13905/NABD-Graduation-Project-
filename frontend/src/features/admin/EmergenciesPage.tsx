import { useQuery } from '@tanstack/react-query';
import { api } from '../../api';
import { useNames } from '../../components/catalogue';
import { Card, Empty, Load, PageTitle } from '../../components/ui';
import { useLang } from '../../i18n';
import { StateBadge } from '../review/caseLabels';

/** Admins follow up on response times. Medical details stay with the doctors. */
export function EmergenciesPage() {
  const { t, pick, date, time } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  return (
    <>
      <PageTitle>{t('Emergencies')}</PageTitle>
      <Card>
        <Load q={q}>
          {(list) => list.length ? (
            <ul className="list-group list-group-flush">
              {list.map((c) => (
                <li key={c.id} className="list-group-item bg-transparent px-0 d-flex flex-wrap justify-content-between gap-2">
                  <span><strong>{pick(c.patientNameEn, c.patientNameAr)}</strong> · {names.specialty(c.specialtyKey)}<small className="d-block text-body-secondary">{date(c.createdAt)} · {time(c.createdAt)} · {c.acknowledgedAt ? t('Answered at {{time}}', { time: time(c.acknowledgedAt) }) : t('No response yet')}</small></span>
                  <StateBadge state={c.state} />
                </li>
              ))}
            </ul>
          ) : <Empty>{t('No emergency cases.')}</Empty>}
        </Load>
      </Card>
    </>
  );
}
