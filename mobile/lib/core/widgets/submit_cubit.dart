import 'package:flutter_bloc/flutter_bloc.dart';

import '../error/api_failure.dart';

typedef SubmitState = ({bool busy, ApiFailure? failure});

/// Runs one form action at a time, and holds its busy and error states.
class SubmitCubit extends Cubit<SubmitState> {
  SubmitCubit() : super((busy: false, failure: null));

  /// True when [action] succeeded.
  Future<bool> run(Future<void> Function() action) async {
    if (state.busy) return false;
    emit((busy: true, failure: null));
    ApiFailure? failure;
    try {
      await action();
    } on ApiFailure catch (e) {
      failure = e;
    } finally {
      // The page may be gone: signing in leaves it.
      if (!isClosed) emit((busy: false, failure: failure));
    }
    return failure == null;
  }

  void clear() => emit((busy: false, failure: null));
}
