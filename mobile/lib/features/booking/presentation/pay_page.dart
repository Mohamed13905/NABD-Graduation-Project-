import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/money.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/booking_repository.dart';
import 'visit_card.dart';

/// Pays for the reserved time, or confirms a free visit.
class PayPage extends StatefulWidget {
  const PayPage({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  @override
  void initState() {
    super.initState();
    // A payment that has already started is followed up first, so nobody pays twice.
    final started = context.read<LocalStore>().payment(context.read<SessionManager>().user.value!.id);
    if (started?['appointmentId'] == widget.appointmentId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/patient/appointments/payment/${started!['id']}');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = context.read<BookingRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(L10n.of(context).payTitle)),
      body: SafeArea(
        child: LoadView<(AppointmentDto, List<PaymentMethod>)>(
          load: () async {
            final visit = await booking.get(widget.appointmentId);
            return (visit, visit.fee == 0 ? const <PaymentMethod>[] : await booking.methods());
          },
          builder: (context, data, _) => BlocProvider(
            create: (_) => SubmitCubit(),
            child: _Pay(visit: data.$1, methods: data.$2),
          ),
        ),
      ),
    );
  }
}

class _Pay extends StatefulWidget {
  const _Pay({required this.visit, required this.methods});

  final AppointmentDto visit;
  final List<PaymentMethod> methods;

  @override
  State<_Pay> createState() => _PayState();
}

class _PayState extends State<_Pay> {
  late PaymentMethod? _method = widget.methods.firstOrNull;
  final _phone = TextEditingController();
  bool _needsPhone = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final booking = context.read<BookingRepository>();
    final store = context.read<LocalStore>();
    final submit = context.read<SubmitCubit>();
    final userId = context.read<SessionManager>().user.value!.id;
    CheckoutDto? checkout;
    await submit.run(() async {
      if (_needsPhone) await booking.savePhone(_phone.text.trim());
      final started = await booking.checkout(widget.visit.id, _method ?? PaymentMethod.card);
      if (started.paymentId != null) {
        await store.setPayment(userId, {'id': started.paymentId, 'appointmentId': widget.visit.id, 'url': started.checkoutUrl});
      }
      checkout = started;
    });
    if (!mounted) return;
    if (submit.state.failure?.code == 'patient.phone_required') return setState(() => _needsPhone = true);
    if (checkout == null) return;
    // A free visit has no payment and is confirmed at once.
    final id = checkout!.paymentId;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L10n.of(context).bookingConfirmed)));
      context.go('/patient/appointments');
    } else {
      context.go('/patient/appointments/payment/$id', extra: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final visit = widget.visit;
    final isFree = visit.fee == 0;
    final amount = isFree ? l10n.free : money(visit.fee, visit.currency, l10n.localeName);
    final otherTime = TextButton(
      onPressed: () => context.go(
        Uri(path: '/patient/book', queryParameters: {'specialty': visit.specialtyKey, 'conversation': ?visit.conversationId}).toString(),
      ),
      child: Text(l10n.otherTime),
    );
    const gap = SizedBox(height: 16);
    if (visit.status != AppointmentStatus.held) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VisitCard(visit),
          if (visit.status != AppointmentStatus.confirmed) ...[Note(l10n.holdOver), otherTime],
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        VisitCard(
          visit,
          children: [
            const Divider(height: 24),
            Row(
              children: [
                Expanded(child: Text(l10n.total)),
                Text(amount, style: context.text.titleMedium),
              ],
            ),
          ],
        ),
        if (!isFree && widget.methods.isEmpty)
          Note(l10n.payNoMethods)
        else ...[
          if (!isFree) ...[
            Text(l10n.payMethod, style: context.text.titleSmall),
            RadioGroup<PaymentMethod>(
              groupValue: _method,
              onChanged: (m) => setState(() => _method = m),
              child: Column(
                children: [
                  for (final m in widget.methods)
                    RadioListTile(
                      value: m,
                      contentPadding: EdgeInsets.zero,
                      title: Text(m == PaymentMethod.card ? l10n.payCard : l10n.payWallet),
                      secondary: Icon(m == PaymentMethod.card ? Icons.credit_card : Icons.account_balance_wallet_outlined),
                    ),
                ],
              ),
            ),
            if (_needsPhone) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _phone,
                autofocus: true,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: InputDecoration(labelText: l10n.phone),
              ),
            ],
            gap,
          ],
          ListenableBuilder(
            listenable: _phone,
            builder: (context, _) => SubmitButton(
              label: isFree
                  ? l10n.confirmBooking
                  : _needsPhone
                  ? l10n.saveAndPay
                  : l10n.pay(amount),
              onPressed: _needsPhone && !isPhone(_phone.text) ? null : _pay,
            ),
          ),
          if (!isFree) ...[
            const SizedBox(height: 12),
            Text(l10n.payRule, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
          ],
        ],
        otherTime,
      ],
    );
  }
}

/// The server's rule: 7 to 15 digits, with an optional plus.
bool isPhone(String text) => RegExp(r'^\+?\d{7,15}$').hasMatch(text.replaceAll(RegExp(r'[ ()-]'), ''));
