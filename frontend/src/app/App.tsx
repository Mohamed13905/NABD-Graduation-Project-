import { QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
import { ClinicBranding } from './Branding';
import { useEffect, useState } from 'react';
import { Link, Route, Routes } from 'react-router-dom';
import { api } from '../api';
import { usesServer } from '../services/http';
import { messagesService } from '../services/messagesService';
import { onMessageCreated } from '../services/signalrService';
import { btn, ToastHost } from '../components/ui';
import { AdminArea } from '../features/admin/AdminArea';
import { LoginPage, RegisterPage } from '../features/auth/AuthPages';
import { AppointmentsPage } from '../features/booking/AppointmentsPage';
import { BookingPage } from '../features/booking/BookingPage';
import { CheckoutPage, PaymentReturnPage } from '../features/booking/CheckoutPage';
import { ExercisesPage } from '../features/exercises/ExercisesPage';
import { ArticlesListPage } from '../features/home/Articles';
import { HomePage } from '../features/home/HomePage';
import { CheckLabsPage } from '../features/labs/CheckLabsPage';
import { LabResultsPage } from '../features/labs/LabResultsPage';
import { RadiologyPage } from '../features/labs/RadiologyPage';
import { MessagesPage } from '../features/messages/MessagesPage';
import { PatientPhysioPage } from '../features/physio/PatientPhysioPage';
import { PatientQueuePage } from '../features/queue/QueuePages';
import { InsurancePage, ProfilePage } from '../features/records/ProfilePage';
import { RecordsPage } from '../features/records/RecordsPage';
import { UploadsPage } from '../features/records/UploadsPage';
import { DoctorArea } from '../features/review/DoctorArea';
import { TriagePage } from '../features/triage/TriagePage';
import { useLang } from '../i18n';
import { AuthProvider, RequireRole, useAuth } from './auth';
import { Layout } from './Layout';

/** Refreshes open screens when data changes. SignalR takes this over with the real backend. */
function LiveUpdates() {
  const qc = useQueryClient();
  useEffect(() => { if (usesServer()) return; const stop = api.subscribe(() => void qc.invalidateQueries()); return () => void stop(); }, [qc]);
  return null;
}

/** Confirms that messages reached this browser, on every page. Reading them is confirmed by the open conversation. */
function DeliveryReceipts() {
  const { user } = useAuth();
  const id = user?.id;
  const role = user?.role;
  useEffect(() => {
    if (!id || (role !== 'Patient' && role !== 'Doctor')) return;
    const service = messagesService(role);
    // A failure only delays the second check until the next message or connection.
    const confirm = (ids?: string[]) => void service.markDelivered(ids).catch(() => {});
    confirm();
    return onMessageCreated((c) => {
      if (!c.messageId) confirm();
      else if (c.isFromDoctor !== (role === 'Doctor')) confirm([c.messageId]);
    });
  }, [id, role]);
  return null;
}

function NotFound() {
  const { t } = useLang();
  return (
    <div className="tw-mx-auto tw-max-w-5xl tw-space-y-4 tw-p-8 tw-text-center">
      <h1 className="tw-text-xl tw-font-medium">{t('Page not found')}</h1>
      <p>{t('Check the address, or go back to the home page.')}</p>
      <Link className={btn()} to="/">{t('Home')}</Link>
    </div>
  );
}

const patient = (page: JSX.Element) => <RequireRole role="Patient">{page}</RequireRole>;

export function App() {
  const [client] = useState(() => new QueryClient({ defaultOptions: { queries: { retry: false, staleTime: 5_000 } } }));
  return (
    <QueryClientProvider client={client}>
      <LiveUpdates />
      <ClinicBranding />
      <AuthProvider>
        <DeliveryReceipts />
        <Routes>
          <Route path="/login" element={<LoginPage />} />
          <Route path="/register" element={<RegisterPage />} />
          <Route path="/forgot-password" element={<LoginPage forgot />} />
          <Route element={<Layout />}>
            <Route element={<HomePage />}>
              <Route index element={null} />
              <Route path="book" element={patient(<BookingPage />)} />
              <Route path="checkout/:id" element={patient(<CheckoutPage />)} />
              <Route path="payment-return" element={patient(<PaymentReturnPage />)} />
            </Route>
            <Route path="articles" element={<ArticlesListPage />} />
            <Route path="appointments" element={patient(<AppointmentsPage />)} />
            <Route path="queue" element={patient(<PatientQueuePage />)} />
            <Route path="records" element={patient(<RecordsPage />)} />
            <Route path="uploads" element={patient(<UploadsPage />)} />
            <Route path="messages" element={patient(<MessagesPage />)} />
            <Route path="triage" element={patient(<TriagePage />)} />
            <Route path="exercises" element={patient(<ExercisesPage />)} />
            <Route path="check-labs" element={patient(<CheckLabsPage />)} />
            <Route path="check-labs/radiology" element={patient(<RadiologyPage />)} />
            <Route path="check-labs/results" element={patient(<LabResultsPage />)} />
            <Route path="physio" element={patient(<PatientPhysioPage />)} />
            <Route path="profile" element={patient(<ProfilePage />)} />
            <Route path="insurance" element={patient(<InsurancePage />)} />
            <Route path="doctor/*" element={<RequireRole role="Doctor"><DoctorArea /></RequireRole>} />
            <Route path="admin/*" element={<RequireRole role="Admin"><AdminArea /></RequireRole>} />
            <Route path="*" element={<NotFound />} />
          </Route>
        </Routes>
      </AuthProvider>
      <ToastHost />
    </QueryClientProvider>
  );
}
