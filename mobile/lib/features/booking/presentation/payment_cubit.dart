import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../data/booking_repository.dart';

typedef PaymentState = ({PaymentDto? payment, ApiFailure? failure});

/// Asks the server for the result until there is one. Nothing the payment page says counts.
class PaymentCubit extends Cubit<PaymentState> {
  PaymentCubit(this._booking, this.id, {Duration every = const Duration(seconds: 4)}) : super((payment: null, failure: null)) {
    _timer = Timer.periodic(every, (_) => load());
    // The server says at once when Paymob confirms.
    _booking.changes.addListener(load);
    load();
  }

  final BookingRepository _booking;
  final String id;
  late final Timer _timer;
  bool _loading = false;

  bool get _isSettled => state.payment != null && state.payment!.status != PaymentStatus.pending;

  Future<void> load() async {
    if (_loading || isClosed || _isSettled) return;
    _loading = true;
    try {
      final payment = await _booking.payment(id);
      if (!isClosed) emit((payment: payment, failure: null));
    } on ApiFailure catch (e) {
      // Offline for a moment is no result, so it keeps asking.
      if (!isClosed) emit((payment: state.payment, failure: e));
    } finally {
      _loading = false;
      if (_isSettled) _timer.cancel();
    }
  }

  @override
  Future<void> close() {
    _booking.changes.removeListener(load);
    _timer.cancel();
    return super.close();
  }
}
