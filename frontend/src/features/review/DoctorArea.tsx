import { useQuery } from '@tanstack/react-query';
import { Activity, ClipboardCheck, Dumbbell, LayoutDashboard, MessageSquare, Newspaper, Pill, Users } from 'lucide-react';
import { Navigate, Route, Routes } from 'react-router-dom';
import { api } from '../../api';
import { useAuth } from '../../app/auth';
import { useDoctors } from '../../components/catalogue';
import { SideLayout, type SideLink } from '../../components/SideLayout';
import { useLang } from '../../i18n';
import { ArticlesPage } from '../articles/ArticlesPage';
import { MessagesPage } from '../messages/MessagesPage';
import { TherapistPage } from '../physio/TherapistPage';
import { DoctorQueuePage } from '../queue/QueuePages';
import { PatientFilePage, PatientsPage } from '../records/PatientsPages';
import { PrescriptionPage } from '../records/PrescriptionPage';
import { EmergencyAlerts } from './EmergencyAlerts';
import { OverviewPage } from './OverviewPage';
import { CasePage, ReviewPage } from './ReviewPages';

export function DoctorArea() {
  const { t } = useLang();
  const { user } = useAuth();
  const doctors = useDoctors();
  const cases = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  const isTherapist = doctors.data?.find((d) => d.id === user?.doctorId)?.specialtyKey === 'physical_therapy';
  const links: SideLink[] = [
    { to: '/doctor/overview', label: t('Overview'), icon: LayoutDashboard },
    { to: '/doctor/review', label: t('Case review'), icon: ClipboardCheck, count: cases.data?.filter((c) => c.state === 'PendingReview').length },
    { to: '/doctor/queue', label: t('Live queue'), icon: Activity },
    { to: '/doctor/patients', label: t('Patients'), icon: Users },
    { to: '/doctor/prescriptions', label: t('E-prescription'), icon: Pill },
    { to: '/doctor/messages', label: t('Messages'), icon: MessageSquare },
    { to: '/doctor/articles', label: t('Articles'), icon: Newspaper },
  ];
  if (isTherapist) links.push({ to: '/doctor/exercises', label: t('Exercises'), icon: Dumbbell });
  return (
    <SideLayout label={t('Doctor workspace')} links={links}>
      <EmergencyAlerts />
      <Routes>
        <Route path="overview" element={<OverviewPage />} />
        <Route path="review" element={<ReviewPage />} />
        <Route path="review/:id" element={<CasePage />} />
        <Route path="queue" element={<DoctorQueuePage />} />
        <Route path="patients" element={<PatientsPage />} />
        <Route path="patients/:id" element={<PatientFilePage />} />
        <Route path="prescriptions" element={<PrescriptionPage />} />
        <Route path="messages" element={<MessagesPage bare />} />
        <Route path="articles" element={<ArticlesPage />} />
        {isTherapist && <Route path="exercises" element={<TherapistPage />} />}
        {doctors.data && <Route path="*" element={<Navigate to="/doctor/overview" replace />} />}
      </Routes>
    </SideLayout>
  );
}

