import { useQuery } from '@tanstack/react-query';
import { Building2, CalendarDays, ChartColumn, MonitorPlay, Siren, UserCog } from 'lucide-react';
import { Navigate, Route, Routes } from 'react-router-dom';
import { api } from '../../api';
import { SideLayout, type SideLink } from '../../components/SideLayout';
import { useLang } from '../../i18n';
import { EmergencyAlerts } from '../review/EmergencyAlerts';
import { AnalyticsPage, PowerBiPage } from './AnalyticsPages';
import { AdminAppointmentsPage } from './AppointmentsPage';
import { ClinicPage, DoctorsPage } from './ManagePages';
import { EmergenciesPage } from './EmergenciesPage';

export function AdminArea() {
  const { t } = useLang();
  const cases = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  const links: SideLink[] = [
    { to: '/admin/appointments', label: t('Appointments and payments'), icon: CalendarDays },
    { to: '/admin/emergencies', label: t('Emergencies'), icon: Siren, count: cases.data?.filter((c) => !c.acknowledgedAt).length },
    { to: '/admin/doctors', label: t('Doctors'), icon: UserCog },
    { to: '/admin/clinic', label: t('Specialties and branches'), icon: Building2 },
    { to: '/admin/analytics', label: t('Analytics'), icon: ChartColumn },
    { to: '/admin/powerbi', label: t('Power BI'), icon: MonitorPlay },
  ];
  return (
    <SideLayout label={t('Clinic admin')} links={links}>
      <EmergencyAlerts />
      <Routes>
        <Route path="appointments" element={<AdminAppointmentsPage />} />
        <Route path="emergencies" element={<EmergenciesPage />} />
        <Route path="doctors" element={<DoctorsPage />} />
        <Route path="clinic" element={<ClinicPage />} />
        <Route path="analytics" element={<AnalyticsPage />} />
        <Route path="powerbi" element={<PowerBiPage />} />
        <Route path="*" element={<Navigate to="/admin/appointments" replace />} />
      </Routes>
    </SideLayout>
  );
}
