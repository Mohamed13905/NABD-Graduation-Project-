import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Activity, Bot, ClipboardList, Dumbbell, LayoutDashboard, MessageCircle, PenLine, Pill, Users } from 'lucide-react';
import { useEffect } from 'react';
import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from '../../app/auth';
import { useDemoLogin } from '../../app/DemoBar';
import { useDoctors, useNames, useSpecialties } from '../../components/catalogue';
import { SideLayout, type SideLink } from '../../components/SideLayout';
import { useLang } from '../../i18n';
import { ArticlesPage } from '../articles/ArticlesPage';
import { MessagesPage } from '../messages/MessagesPage';
import { ExercisesPage, TherapyReviewsPage } from '../physio/TherapistPage';
import { DoctorQueuePage } from '../queue/QueuePages';
import { PatientDrawerProvider } from '../records/PatientDrawer';
import { PatientsPage } from '../records/PatientsPages';
import { PrescriptionPage } from '../records/PrescriptionPage';
import { EmergencyAlerts } from './EmergencyAlerts';
import { OverviewPage } from './OverviewPage';
import { CasePage, isOpen, REVIEWS, ReviewPage } from './ReviewPages';
import { doctorReviewService } from '../../services/doctorReviewService';
import { onReviewQueueChanged } from '../../services/signalrService';

/** Development only: opens another demo doctor's workspace. */
function DemoDoctorSwitch() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const enter = useDemoLogin();
  const doctors = useDoctors().data ?? [];
  const change = (id: string) => {
    const d = doctors.find((x) => x.id === id);
    if (d) void enter(d.nameEn.split(' ')[1].toLowerCase());
  };
  return <select aria-label={t('Demo role')} value={user?.doctorId} onChange={(e) => change(e.target.value)} className="tw-rounded-xl tw-border tw-p-2 tw-text-xs">{doctors.map((d) => <option key={d.id} value={d.id}>{pick(d.nameEn, d.nameAr)} · {names.specialty(d.specialtyKey)}</option>)}</select>;
}

export function DoctorArea() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const doctors = useDoctors();
  const qc = useQueryClient();
  const cases = useQuery({ queryKey: REVIEWS, queryFn: doctorReviewService.list });
  // New or updated review items, live. Stops listening when the workspace closes.
  useEffect(() => onReviewQueueChanged(() => {
    void qc.invalidateQueries({ queryKey: REVIEWS });
    void qc.invalidateQueries({ queryKey: ['review'] });
    void qc.invalidateQueries({ queryKey: ['review-cases'] });
  }), [qc]);
  const specialties = useSpecialties();
  const mine = doctors.data?.find((d) => d.id === user?.doctorId)?.specialtyKey;
  const isTherapist = specialties.data?.some((s) => s.key === mine && s.module === 'physical_therapy');
  const links: SideLink[] = [
    { to: '/doctor/overview', label: t('Overview'), icon: LayoutDashboard },
    { to: '/doctor/review', label: t('AI Review'), icon: Bot, count: cases.data?.filter(isOpen).length },
    { to: '/doctor/queue', label: pick('Live Queue', 'قائمة الانتظار'), icon: Users },
    { to: '/doctor/patients', label: t('Patients List'), icon: ClipboardList },
    ...(isTherapist ? [{ to: '/doctor/physio', label: t('Smart Physical Therapy'), icon: Activity }] : []),
    { to: '/doctor/prescriptions', label: t('E-Prescription'), icon: Pill },
    { to: '/doctor/messages', label: t('Messages'), icon: MessageCircle },
    { to: '/doctor/articles', label: t('Publish Article'), icon: PenLine },
    ...(isTherapist ? [{ to: '/doctor/exercises', label: t('Exercises'), icon: Dumbbell }] : []),
  ];
  return (
    <PatientDrawerProvider>
      <SideLayout label={t('Doctor Workspace')} top={import.meta.env.DEV && <DemoDoctorSwitch />} links={links}>
        <EmergencyAlerts />
        <Routes>
          <Route path="overview" element={<OverviewPage />} />
          <Route path="review" element={<ReviewPage />} />
          <Route path="review/:id" element={<CasePage />} />
          <Route path="queue" element={<DoctorQueuePage />} />
          <Route path="patients" element={<PatientsPage />} />
          <Route path="prescriptions" element={<PrescriptionPage />} />
          <Route path="messages" element={<MessagesPage bare />} />
          <Route path="articles" element={<ArticlesPage />} />
          {isTherapist && <Route path="physio" element={<TherapyReviewsPage />} />}
          {isTherapist && <Route path="exercises" element={<ExercisesPage />} />}
          {doctors.data && specialties.data && <Route path="*" element={<Navigate to="/doctor/overview" replace />} />}
        </Routes>
      </SideLayout>
    </PatientDrawerProvider>
  );
}
