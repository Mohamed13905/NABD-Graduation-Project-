import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../data/booking_repository.dart';
import 'checkout_view.dart';
import 'payment_cubit.dart';

/// The result of one payment, as the server knows it.
class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key, required this.id, this.opensCheckout = false});

  final String id;

  /// Opens the payment page at once, right after checkout.
  final bool opensCheckout;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => PaymentCubit(context.read<BookingRepository>(), id),
    child: _Result(id: id, opensCheckout: opensCheckout),
  );
}

class _Result extends StatefulWidget {
  const _Result({required this.id, required this.opensCheckout});

  final String id;
  final bool opensCheckout;

  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> {
  late final _store = context.read<LocalStore>();
  late final _userId = context.read<SessionManager>().user.value!.id;
  late final _lifecycle = AppLifecycleListener(onResume: () => context.read<PaymentCubit>().load());

  /// Kept in memory too, because the stored copy goes once there is a result.
  late final _started = switch (_store.payment(_userId)) {
    final p? when p['id'] == widget.id => p,
    _ => null,
  };
  Route<void>? _checkout;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    if (widget.opensCheckout) WidgetsBinding.instance.addPostFrameCallback((_) => _openCheckout());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Always the same address, so opening it twice is still one payment.
  Future<void> _openCheckout() async {
    final url = _started?['url'] as String?;
    if (!mounted || url == null || _checkout != null) return;
    final cubit = context.read<PaymentCubit>();
    final route = _checkout = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          context.read<AppConfig>().usesDemoData ? DemoCheckoutPage(paymentId: widget.id) : CheckoutView(url: url, paymentId: widget.id),
    );
    await Navigator.of(context).push(route);
    _checkout = null;
    await cubit.load();
  }

  void _onResult(BuildContext context, PaymentState state) {
    final status = state.payment?.status;
    if (status == null || status == PaymentStatus.pending) return;
    if (_started != null) _store.setPayment(_userId, null);
    // After a declined card, Paymob's page may offer another try, so only a paid one closes it.
    if (_checkout case final route? when status == PaymentStatus.paid && route.isActive) Navigator.of(context).removeRoute(route);
  }

  /// Leaves this payment behind and starts another.
  Future<void> _payAgain(PaymentDto payment) async {
    await _store.setPayment(_userId, null);
    if (mounted) context.go('/patient/appointments/pay/${payment.appointmentId}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.payTitle)),
      body: SafeArea(
        child: BlocConsumer<PaymentCubit, PaymentState>(
          listener: _onResult,
          builder: (context, state) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              ..._content(l10n, state.payment),
              if (state.failure case final failure?) ...[const SizedBox(height: 16), ErrorNote(failure)],
              const SizedBox(height: 16),
              OutlinedButton(onPressed: () => context.go('/patient/appointments'), child: Text(l10n.appointmentsTitle)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(L10n l10n, PaymentDto? payment) {
    Widget button(String label, VoidCallback onPressed) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: FilledButton(
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
    final isBooked = const {AppointmentStatus.confirmed, AppointmentStatus.completed}.contains(payment?.appointmentStatus);
    return switch (payment?.status) {
      null || PaymentStatus.pending => [
        const Center(
          child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
        ),
        _Message(title: l10n.paymentWaiting, body: l10n.paymentWaitingBody),
        if (_started != null) button(l10n.openPayment, _openCheckout),
        if (payment != null)
          TextButton(
            onPressed: () => _payAgain(payment),
            child: Text(l10n.notPaidOther, textAlign: TextAlign.center),
          ),
      ],
      PaymentStatus.paid when isBooked => [
        _Message(icon: Icons.check_circle_outline, color: context.nabd.success, title: l10n.bookingConfirmed),
      ],
      // The money arrived after the time was given to someone else, or for a cancelled visit.
      PaymentStatus.paid => [
        _Message(icon: Icons.info_outline, color: context.nabd.warning, title: l10n.paidTooLate, body: l10n.paidTooLateBody),
      ],
      PaymentStatus.refunded => [_Message(icon: Icons.info_outline, color: context.nabd.accent, title: l10n.paymentRefunded)],
      PaymentStatus.failed => [
        _Message(icon: Icons.highlight_off, color: context.colors.error, title: l10n.paymentFailed, body: l10n.paymentFailedBody),
        button(l10n.retry, () => _payAgain(payment!)),
      ],
    };
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, this.body, this.icon, this.color});

  final String title;
  final String? body;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      children: [
        if (icon != null) Icon(icon, size: 72, color: color),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: context.text.titleLarge),
        if (body != null) ...[const SizedBox(height: 8), Text(body!, textAlign: TextAlign.center)],
      ],
    ),
  );
}
