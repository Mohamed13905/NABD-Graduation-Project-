import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../core/contracts/enums.dart';
import '../core/session/session_manager.dart';
import '../features/analytics/presentation/analytics_pages.dart';
import '../features/auth/presentation/forgot_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/booking/presentation/appointments_page.dart';
import '../features/booking/presentation/booking_page.dart';
import '../features/booking/presentation/pay_page.dart';
import '../features/booking/presentation/payment_page.dart';
import '../features/clinic/clinic_cubit.dart';
import '../features/clinic/presentation/clinic_page.dart';
import '../features/home/presentation/home_pages.dart';
import '../features/messages/presentation/thread_list_page.dart';
import '../features/messages/presentation/thread_page.dart';
import '../features/physio/presentation/exercise_page.dart';
import '../features/physio/presentation/patient_physio_page.dart';
import '../features/physio/presentation/therapist_page.dart';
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
String? redirectFor({required UserRole? role, required bool hasClinic, required String location, bool canUsePhysicalTherapy = false}) {
  if (role != null) {
    final home = homeOf(role);
    final isPhysio = location == '$home/physio' || location.startsWith('$home/physio/');
    if (isPhysio && !canUsePhysicalTherapy) return home;
    return location == home || location.startsWith('$home/') ? null : home;
  }
  if (!hasClinic) return location == '/clinic' ? null : '/clinic';
  return const {'/clinic', '/login', '/register', '/forgot'}.contains(location) ? null : '/login';
}

/// Runs again when the user signs in or out, or the session ends.
GoRouter createRouter(SessionManager session, ClinicCubit clinic) => GoRouter(
  initialLocation: '/login',
  refreshListenable: session.user,
  redirect: (_, state) => redirectFor(
    role: session.user.value?.role,
    hasClinic: clinic.isChosen,
    location: state.matchedLocation,
    canUsePhysicalTherapy: session.user.value?.canUsePhysicalTherapy ?? false,
  ),
  routes: [
    GoRoute(path: '/clinic', builder: (_, _) => const ClinicPage()),
    GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
    GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
    GoRoute(path: '/forgot', builder: (_, _) => const ForgotPage()),
    GoRoute(
      path: '/patient',
      builder: (_, _) => const PatientHomePage(),
      routes: [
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
          builder: (_, state) =>
              BookingPage(specialtyKey: state.uri.queryParameters['specialty'], conversationId: state.uri.queryParameters['conversation']),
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
          builder: (_, _) => const TriageListPage(),
          routes: [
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
        GoRoute(path: 'analytics', builder: (_, _) => const DoctorAnalyticsPage()),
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
