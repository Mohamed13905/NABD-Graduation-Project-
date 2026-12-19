import { useQuery } from '@tanstack/react-query';
import { api } from '../../api';
import { useAuth } from '../../app/auth';
import { useNames } from '../../components/catalogue';
import { Card, Empty, Load, PageTitle, Stat } from '../../components/ui';
import { useLang } from '../../i18n';
import { StatusBadge } from '../booking/StatusBadge';
import { CaseList, isOpen } from './ReviewPages';

export function OverviewPage() {
  const { t, pick, date, time } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const appointments = useQuery({ queryKey: ['doctor-appointments'], queryFn: api.doctorAppointments });
  const cases = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  const queue = useQuery({ queryKey: ['doctor-queue'], queryFn: api.doctorQueue });
  const today = new Date().toDateString();
  return (
    <>
      <PageTitle lead={date(new Date().toISOString())}>{user && t('Hello, {{name}}', { name: pick(user.nameEn, user.nameAr) })}</PageTitle>
      <Load q={appointments}>
        {(all) => {
          const mine = all.filter((a) => new Date(a.startsAt).toDateString() === today && a.status !== 'Cancelled');
          const upcoming = all.filter((a) => a.status === 'Confirmed' && new Date(a.startsAt).getTime() > Date.now() && !mine.includes(a)).slice(0, 5);
          const row = (a: (typeof all)[number], label: string) => (
            <li key={a.id} className="list-group-item bg-transparent px-0 d-flex flex-wrap justify-content-between gap-2">
              <span><strong>{label}</strong> · {pick(a.patientNameEn, a.patientNameAr)} <small className="text-body-secondary">{names.branch(a.branchId)}</small></span><StatusBadge status={a.status} />
            </li>
          );
          return (
            <div className="d-flex flex-column gap-4">
              <div className="row row-cols-1 row-cols-sm-3 g-3">
                <div className="col"><Stat label={t('Today’s appointments')} value={mine.length} /></div>
                <div className="col"><Stat label={t('Cases to review')} value={cases.data?.filter(isOpen).length ?? '—'} /></div>
                <div className="col"><Stat label={t('Waiting in queue')} value={queue.data?.filter((x) => x.status === 'Waiting').length ?? '—'} /></div>
              </div>
              <Card title={t('Today’s appointments')}>{mine.length ? <ul className="list-group list-group-flush">{mine.map((a) => row(a, time(a.startsAt)))}</ul> : <Empty>{t('No appointments today.')}</Empty>}</Card>
              <Card title={t('Next appointments')}>{upcoming.length ? <ul className="list-group list-group-flush">{upcoming.map((a) => row(a, `${date(a.startsAt)} ${time(a.startsAt)}`))}</ul> : <Empty>{t('No upcoming appointments.')}</Empty>}</Card>
              <Card title={t('Cases to review')}><Load q={cases}>{(list) => <CaseList cases={list.filter(isOpen).slice(0, 5)} />}</Load></Card>
            </div>
          );
        }}
      </Load>
    </>
  );
}
