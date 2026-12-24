import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_config.dart';
import '../core/contracts/clinic_dtos.dart';
import '../core/contracts/enums.dart';
import '../core/files/file_opener.dart';
import '../core/files/picked_file.dart';
import '../core/l10n/generated/app_localizations.dart';
import '../core/live/live_service.dart';
import '../core/live/signalr_connection.dart';
import '../core/network/api_client.dart';
import '../core/network/demo/demo_backend.dart';
import '../core/outbox/outbox.dart';
import '../core/session/session_manager.dart';
import '../core/storage/local_store.dart';
import '../core/theme/app_theme.dart';
import '../core/voice/voice_service.dart';
import '../features/analytics/data/analytics_repository.dart';
import '../features/articles/data/article_repository.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/booking/data/booking_repository.dart';
import '../features/clinic/clinic_cubit.dart';
import '../features/clinic/data/catalogue_repository.dart';
import '../features/labs/data/analysis_service.dart';
import '../features/messages/data/message_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/patients/data/patient_repository.dart';
import '../features/physio/data/physio_repository.dart';
import '../features/physio/tracking/camera_pose_source.dart';
import '../features/physio/tracking/pose_source.dart';
import '../features/physio/tracking/sample_pose_source.dart';
import '../features/queue/data/queue_repository.dart';
import '../features/records/data/records_repository.dart';
import '../features/review/data/review_repository.dart';
import '../features/review/presentation/doctor_emergency.dart';
import '../features/triage/data/triage_repository.dart';
import '../features/triage/presentation/emergency.dart';
import 'router.dart';
import 'settings_cubit.dart';

/// The objects every feature shares.
class AppServices {
  AppServices._(this.config, this.store, this.session, this.api, this.live);

  /// Tests pass [demoBackend] to cut its connection.
  factory AppServices.create(AppConfig config, LocalStore store, {DemoBackend? demoBackend}) {
    final session = SessionManager(store);
    final demo = config.usesDemoData ? demoBackend ?? DemoBackend(hasVisitToday: true) : null;
    return AppServices._(
      config,
      store,
      session,
      createApiClient(config, store, session, adapter: demo),
      LiveService(session, demo?.connect ?? (hub) => SignalRConnection(config, session, hub)),
    );
  }

  final AppConfig config;
  final LocalStore store;
  final SessionManager session;
  final ApiClient api;
  final LiveService live;
}

class NabdApp extends StatefulWidget {
  const NabdApp({
    super.key,
    required this.services,
    this.files = const FileChooser(),
    this.opener = const FileOpener(),
    this.poses,
    this.voice = const VoiceService(),
    this.analysis = const AnalysisService(),
  });

  final AppServices services;
  final FileChooser files;
  final FileOpener opener;

  /// Where body poses come from. By default the camera, or a sample motion for demo data on a computer.
  final PoseSources? poses;

  /// Give it a transcriber once speech-to-text exists.
  final VoiceService voice;

  /// Give it a provider once the endpoints that read scans and lab reports exist.
  final AnalysisService analysis;

  @override
  State<NabdApp> createState() => _NabdAppState();
}

class _NabdAppState extends State<NabdApp> {
  late final _services = widget.services;
  late final _settings = SettingsCubit(_services.store);
  late final _clinic = ClinicCubit(_services.api, _services.store, _services.config);
  late final _auth = AuthRepository(_services.api, _services.session, _services.store);
  late final _catalogue = CatalogueRepository(_services.api);
  late final _booking = BookingRepository(_services.api);
  late final _physio = PhysioRepository(_services.api, _services.session);
  late final _reviews = ReviewRepository(_services.api);
  late final _triage = TriageRepository(_services.api, _services.session);
  late final _messages = MessageRepository(_services.api, _services.session, _services.live.events);
  late final _analytics = AnalyticsRepository(_services.api);
  late final _notifications = NotificationRepository(_services.api);
  late final _queue = QueueRepository(_services.api);
  late final _records = RecordsRepository(_services.api, _services.session);
  late final _patients = PatientRepository(_services.api);
  late final _articles = ArticleRepository(_services.api);
  late final _outbox = Outbox(
    _services.store,
    _services.session,
    (m) => switch (m.kind) {
      OutboxKind.triage => _triage.send(m.place, OutgoingMessage(text: m.text, id: m.id)),
      OutboxKind.direct => _messages.sendWaiting(m),
    },
  );
  late final _lifecycle = AppLifecycleListener(
    onPause: () => _services.live.isForeground = false,
    onResume: () {
      _services.live.isForeground = true;
      _outbox.flush();
    },
  );
  late final _router = createRouter(_services.session, _clinic, _services.store);

  @override
  void initState() {
    super.initState();
    _clinic.refresh();
    _services.session.restore();
    _services.session.user.addListener(_onUser);
    widget.opener.clear();
    _lifecycle;
    _messages;
    _services.live
      ..events.listen(_onLive)
      ..start();
  }

  /// Opened files are copies outside the encrypted store, so they go when the user does.
  void _onUser() {
    if (_services.session.user.value == null) {
      widget.opener.clear();
    } else {
      // Signed in, or the token was renewed: the server can be reached.
      _outbox.flush();
    }
  }

  /// Live updates carry ids only, so each one makes the open screens read their data again. Messages listen for themselves.
  void _onLive(LiveEvent event) {
    if (event.isConnected) _outbox.flush();
    switch (event.hub) {
      case LiveHub.conversations when _services.session.user.value?.role == UserRole.doctor:
        _reviews.refresh(emergencyId: event.name == 'EmergencyRaised' ? event.data['conversationId'] as String? : null);
      case LiveHub.conversations:
        _triage.refresh();
      case LiveHub.queue:
        _queue.refresh();
      case LiveHub.notifications:
        if (event.name == 'NotificationCreated' || event.isConnected) {
          _notifications.refresh();
          // A new exercise, prescription or doctor's comment arrives as a notification.
          _physio.refresh();
          _records.refresh();
        }
        if (event.name != 'NotificationCreated') _booking.refresh();
      case LiveHub.chat:
    }
  }

  @override
  void dispose() {
    _services.session.user.removeListener(_onUser);
    _services.live.dispose();
    _lifecycle.dispose();
    _router.dispose();
    _outbox.dispose();
    _messages.dispose();
    _triage.dispose();
    _reviews.dispose();
    _booking.dispose();
    _notifications.dispose();
    _queue.dispose();
    _records.dispose();
    _patients.dispose();
    _articles.dispose();
    _physio.dispose();
    _clinic.close();
    _settings.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _services.config),
        RepositoryProvider.value(value: _services.session),
        RepositoryProvider.value(value: _services.api),
        RepositoryProvider.value(value: _auth),
        RepositoryProvider.value(value: widget.files),
        RepositoryProvider.value(value: widget.opener),
        RepositoryProvider.value(value: widget.voice),
        RepositoryProvider.value(value: widget.analysis),
        RepositoryProvider.value(value: _services.store),
        RepositoryProvider.value(value: _catalogue),
        RepositoryProvider.value(value: _triage),
        RepositoryProvider.value(value: _reviews),
        RepositoryProvider.value(value: _booking),
        RepositoryProvider.value(value: _physio),
        RepositoryProvider<PoseSources>.value(
          value:
              widget.poses ??
              (_services.config.usesDemoData && !CameraPoseSources.isSupported ? const SamplePoseSources() : const CameraPoseSources()),
        ),
        RepositoryProvider.value(value: _messages),
        RepositoryProvider.value(value: _analytics),
        RepositoryProvider.value(value: _outbox),
        RepositoryProvider.value(value: _notifications),
        RepositoryProvider.value(value: _queue),
        RepositoryProvider.value(value: _records),
        RepositoryProvider.value(value: _articles),
        RepositoryProvider.value(value: _patients),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _settings),
          BlocProvider.value(value: _clinic),
        ],
        child: BlocConsumer<ClinicCubit, ClinicDto?>(
          listener: (_, clinic) {
            if (clinic != null) _settings.useClinicLanguage(clinic.language);
          },
          builder: (context, clinic) => BlocBuilder<SettingsCubit, SettingsState>(
            builder: (context, settings) {
              ThemeData theme(Brightness b) =>
                  buildTheme(brand: ClinicCubit.brandOf(clinic), brightness: b, languageCode: settings.languageCode);
              return MaterialApp.router(
                onGenerateTitle: (context) => clinic?.name.of(settings.languageCode) ?? L10n.of(context).appName,
                debugShowCheckedModeBanner: false,
                theme: theme(Brightness.light),
                darkTheme: theme(Brightness.dark),
                themeMode: settings.isDark ? ThemeMode.dark : ThemeMode.light,
                // The locale also sets the direction: right to left for Arabic.
                locale: Locale(settings.languageCode),
                supportedLocales: L10n.supportedLocales,
                localizationsDelegates: L10n.localizationsDelegates,
                routerConfig: _router,
                builder: (_, child) => EmergencyGate(
                  navigator: _router.routerDelegate.navigatorKey,
                  child: DoctorEmergencyGate(navigator: _router.routerDelegate.navigatorKey, child: child!),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
