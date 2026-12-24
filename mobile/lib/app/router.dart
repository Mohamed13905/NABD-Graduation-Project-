import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../core/contracts/enums.dart';
import '../core/session/session_manager.dart';
import '../core/storage/local_store.dart';
import '../features/analytics/presentation/analytics_pages.dart';
import '../features/articles/presentation/article_pages.dart';
import '../features/articles/presentation/my_articles_page.dart';
import '../features/auth/presentation/forgot_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/auth/presentation/welcome_page.dart';
import '../features/booking/presentation/appointments_page.dart';
import '../features/booking/presentation/booking_page.dart';
import '../features/booking/presentation/pay_page.dart';
import '../features/booking/presentation/payment_page.dart';
import '../features/clinic/clinic_cubit.dart';
import '../features/clinic/presentation/branches_page.dart';
import '../features/clinic/presentation/clinic_page.dart';
import '../features/clinic/presentation/doctors_page.dart';
import '../features/exercises/presentation/exercises_page.dart';
import '../features/home/presentation/account_page.dart';
import '../features/home/presentation/home_pages.dart';
import '../features/labs/presentation/lab_results_page.dart';
import '../features/labs/presentation/labs_page.dart';
import '../features/labs/presentation/radiology_page.dart';
import '../features/messages/presentation/thread_list_page.dart';
import '../features/messages/presentation/thread_page.dart';
import '../features/notifications/presentation/notifications_page.dart';
import '../features/patients/presentation/patient_page.dart';
import '../features/patients/presentation/patients_page.dart';
import '../features/patients/presentation/prescription_page.dart';
import '../features/physio/presentation/exercise_page.dart';
import '../features/physio/presentation/patient_physio_page.dart';
import '../features/physio/presentation/therapist_page.dart';
import '../features/queue/presentation/doctor_queue.dart';
import '../features/queue/presentation/my_queue.dart';
import '../features/records/presentation/insurance_page.dart';
import '../features/records/presentation/profile_page.dart';
import '../features/records/presentation/records_page.dart';
import '../features/records/presentation/upload_page.dart';
import '../features/review/presentation/review_list_page.dart';
import '../features/review/presentation/review_page.dart';
import '../features/triage/presentation/triage_chat_page.dart';
import '../features/triage/presentation/triage_list_page.dart';
import '../features/triage/presentation/triage_start_page.dart';

String homeOf(UserRole role) => switch (role) {
  UserRole.patient => '/patient',
  UserRole.doctor => '/doctor',
  UserRole.admin || UserRole.platformAdmin => '/staff',
};

/// Where to go instead of [location], or null to stay. Each role sees only the pages under its own home.
/// This is for a clear app, not for security: the server checks the role on every request.
///
/// Smart Physical Therapy opens only for patients with a physical therapy booking and for physical therapists.
///
/// New visitors see the introduction once, before anything else.
String? redirectFor({
  required UserRole? role,
  required bool hasClinic,
  required String location,
  bool canUsePhysicalTherapy = false,
  bool hasSeenWelcome = true,
}) {
  if (role != null) {
    final home = homeOf(role);
    final isPhysio = location == '$home/physio' || location.startsWith('$home/physio/');
    if (isPhysio && !canUsePhysicalTherapy) return home;
    return location == home || location.startsWith('$home/') ? null : home;
  }
  if (!hasSeenWelcome) return location == '/welcome' ? null : '/welcome';
  if (!hasClinic) return location == '/clinic' ? null : '/clinic';
  return const {'/clinic', '/login', '/register', '/forgot'}.contains(location) ? null : '/login';
}

/// Runs again when the user signs in or out, or the session ends.
GoRouter createRouter(SessionManager session, ClinicCubit clinic, LocalStore store) => GoRouter(
  initialLocation: '/login',
  refreshListenable: session.user,
  redirect: (_, state) => redirectFor(
    role: session.user.value?.role,
    hasClinic: clinic.isChosen,
    hasSeenWelcome: store.hasSeenWelcome,
    location: state.matchedLocation,
    canUsePhysicalTherapy: session.user.value?.canUsePhysicalTherapy ?? false,
  ),
  routes: [
    GoRoute(path: '/welcome', builder: (_, _) => const WelcomePage()),
    GoRoute(path: '/clinic', builder: (_, _) => const ClinicPage()),
    GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
    GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
    GoRoute(path: '/forgot', builder: (_, _) => const ForgotPage()),
    GoRoute(
      path: '/patient',
      builder: (_, _) => const PatientHomePage(),
      routes: [
        GoRoute(path: 'account', builder: (_, _) => const AccountPage()),
        GoRoute(path: 'notifications', builder: (_, _) => const NotificationsPage()),
        GoRoute(path: 'queue', builder: (_, _) => const MyQueuePage()),
        GoRoute(path: 'profile', builder: (_, _) => const ProfilePage()),
        GoRoute(path: 'insurance', builder: (_, _) => const InsurancePage()),
        GoRoute(path: 'branches', builder: (_, _) => const BranchesPage()),
        GoRoute(
          path: 'articles',
          builder: (_, _) => const ArticlesPage(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => ArticlePage(id: state.pathParameters['id']!),
            ),
          ],
        ),
        GoRoute(
          path: 'records',
          builder: (_, _) => const RecordsPage(),
          routes: [GoRoute(path: 'upload', builder: (_, _) => const UploadPage())],
        ),
        GoRoute(
          path: 'doctors',
          builder: (_, state) => DoctorsPage(specialtyKey: state.uri.queryParameters['specialty']),
        ),
        GoRoute(path: 'exercises', builder: (_, _) => const ExercisesPage()),
        GoRoute(
          path: 'labs',
          builder: (_, _) => const LabsPage(),
          routes: [
            GoRoute(path: 'radiology', builder: (_, _) => const RadiologyPage()),
            GoRoute(path: 'results', builder: (_, _) => const LabResultsPage()),
          ],
        ),
        GoRoute(
          path: 'physio',
          builder: (_, _) => const PatientPhysioPage(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => ExercisePage(key: ValueKey(state.pathParameters['id']), prescriptionId: state.pathParameters['id']!),
            ),
          ],
        ),
        GoRoute(
          path: 'book',
          builder: (_, state) => BookingPage(
            specialtyKey: state.uri.queryParameters['specialty'],
            conversationId: state.uri.queryParameters['conversation'],
            doctorId: state.uri.queryParameters['doctor'],
          ),
        ),
        GoRoute(
          path: 'appointments',
          builder: (_, _) => const AppointmentsPage(),
          routes: [
            GoRoute(
              path: 'pay/:id',
              builder: (_, state) => PayPage(appointmentId: state.pathParameters['id']!),
            ),
            // The payment page opens by itself right after checkout.
            GoRoute(
              path: 'payment/:id',
              builder: (_, state) => PaymentPage(id: state.pathParameters['id']!, opensCheckout: state.extra == true),
            ),
          ],
        ),
        GoRoute(
          path: 'messages',
          builder: (_, _) => const ThreadListPage(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => ThreadPage(key: ValueKey(state.pathParameters['id']), otherId: state.pathParameters['id']!),
            ),
          ],
        ),
        GoRoute(
          path: 'triage',
          builder: (_, _) => const TriageStartPage(),
          routes: [
            GoRoute(path: 'history', builder: (_, _) => const TriageListPage()),
            // The text to carry over is passed along when a chat belonged to another specialty.
            GoRoute(
              path: 'new',
              builder: (_, state) => TriageStartPage(firstText: state.extra as String?),
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) => TriageChatPage(key: ValueKey(state.pathParameters['id']), id: state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/doctor',
      builder: (_, _) => const DoctorHomePage(),
      routes: [
        GoRoute(path: 'account', builder: (_, _) => const AccountPage()),
        GoRoute(path: 'notifications', builder: (_, _) => const NotificationsPage()),
        GoRoute(path: 'queue', builder: (_, _) => const DoctorQueuePage()),
        GoRoute(path: 'analytics', builder: (_, _) => const DoctorAnalyticsPage()),
        GoRoute(
          path: 'patients',
          builder: (_, _) => const PatientsPage(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => PatientPage(key: ValueKey(state.pathParameters['id']), id: state.pathParameters['id']!),
              routes: [
                // The key clears the form for another patient, so nothing goes to the wrong person.
                GoRoute(
                  path: 'prescribe',
                  builder: (_, state) =>
                      PrescriptionPage(key: ValueKey(state.pathParameters['id']), patientId: state.pathParameters['id']!),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: 'articles',
          builder: (_, _) => const MyArticlesPage(),
          routes: [
            GoRoute(path: 'new', builder: (_, _) => const ArticleFormPage()),
            GoRoute(
              path: ':id',
              builder: (_, state) => ArticleFormPage(key: ValueKey(state.pathParameters['id']), id: state.pathParameters['id']),
            ),
          ],
        ),
        GoRoute(
          path: 'physio',
          builder: (_, _) => const TherapistPage(),
          routes: [GoRoute(path: 'prescribe', builder: (_, _) => const PrescribePage())],
        ),
        GoRoute(
          path: 'messages',
          builder: (_, _) => const ThreadListPage(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => ThreadPage(key: ValueKey(state.pathParameters['id']), otherId: state.pathParameters['id']!),
            ),
          ],
        ),
        GoRoute(
          path: 'reviews',
          builder: (_, _) => const ReviewListPage(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => ReviewPage(key: ValueKey(state.pathParameters['id']), id: state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/staff',
      builder: (_, _) => const StaffPage(),
      routes: [GoRoute(path: 'analytics', builder: (_, _) => const ClinicAnalyticsPage())],
    ),
  ],
);
