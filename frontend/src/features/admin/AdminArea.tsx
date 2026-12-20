import { useQuery } from '@tanstack/react-query';
import { Banknote, Building2, CalendarDays, ChartColumn, Stethoscope, TrendingUp, TriangleAlert, UserX } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { Navigate, Route, Routes } from 'react-router-dom';
import { api } from '../../api';
import { addDays, localDate } from '../../api/mock/slots';
import { SideLayout, type SideLink } from '../../components/SideLayout';
import { PageName } from '../../components/ui';
import { useLang } from '../../i18n';
import { EmergencyAlerts } from '../review/EmergencyAlerts';
import { AdminAppointments } from './AppointmentsPage';
import { EmergenciesPage } from './EmergenciesPage';
import { ClinicTables, DoctorsTable } from './ManagePages';
import { PowerBiPage } from './PowerBiPage';
import { DateRange, type Range } from './range';
import { NoShow, Revenue } from './Reports';

const Section = ({ name, children }: { name: string; children: ReactNode }) => <><PageName>{name}</PageName><div className="tw-space-y-4">{children}</div></>;

export function AdminArea() {
  const { t } = useLang();
  const cases = useQuery({ queryKey: ['review-cases'], queryFn: api.reviewCases });
  // One date range is shared by every report.
  const [range, setRange] = useState<Range>(() => ({ from: localDate(addDays(new Date(), -29)), to: localDate(new Date()) }));
  const names = {
    appointments: t('Appointments'), payments: t('Collected Payments'), noshow: t('No-Show Rate'), doctors: t('Doctors Management'),
    clinic: t('Clinic Management'), powerbi: t('Advanced Analytics'), analytics: t('Analytics'), emergencies: t('Emergencies'),
  };
  const icons = { appointments: CalendarDays, payments: Banknote, noshow: UserX, doctors: Stethoscope, clinic: Building2, powerbi: ChartColumn, analytics: TrendingUp, emergencies: TriangleAlert };
  const links = (Object.keys(names) as (keyof typeof names)[]).map((k): SideLink => ({ to: `/admin/${k}`, label: names[k], icon: icons[k], count: k === 'emergencies' ? cases.data?.filter((c) => !c.acknowledgedAt).length : undefined }));
  const dates = <DateRange range={range} onChange={setRange} />;
  return (
    <SideLayout label={t('Clinic Admin')} links={links}>
      <EmergencyAlerts />
      <Routes>
        <Route path="appointments" element={<Section name={names.appointments}>{dates}<AdminAppointments range={range} /></Section>} />
        <Route path="payments" element={<Section name={names.payments}>{dates}<Revenue range={range} /></Section>} />
        <Route path="noshow" element={<Section name={names.noshow}>{dates}<NoShow range={range} /></Section>} />
        <Route path="doctors" element={<Section name={names.doctors}><DoctorsTable /></Section>} />
        <Route path="clinic" element={<Section name={names.clinic}><DoctorsTable /><ClinicTables /></Section>} />
        <Route path="powerbi" element={<PowerBiPage />} />
        <Route path="analytics" element={<Section name={names.analytics}>{dates}<Revenue range={range} /><NoShow range={range} /></Section>} />
        <Route path="emergencies" element={<EmergenciesPage />} />
        <Route path="*" element={<Navigate to="/admin/appointments" replace />} />
      </Routes>
    </SideLayout>
  );
}
