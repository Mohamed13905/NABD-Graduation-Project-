import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../data/review_repository.dart';

typedef ReviewState = ({ReviewDto? review, ApiFailure? failure});

/// One review item, open on the doctor's screen.
class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit(this._reviews, this.id) : super((review: null, failure: null)) {
    load();
  }

  final ReviewRepository _reviews;
  final String id;

  Future<void> load() async {
    try {
      _show((review: await _reviews.get(id), failure: null));
    } on ApiFailure catch (e) {
      _show((review: state.review, failure: e));
    }
  }

  /// Throws an [ApiFailure]. When the item has changed since it was read, the new one is loaded first,
  /// so the doctor decides on what is really there.
  Future<void> decide(ReviewAction action, {String? text}) async {
    try {
      _show((review: await _reviews.decide(id, state.review!.rowVersion, action, text: text), failure: null));
    } on ApiFailure catch (e) {
      if (e.kind == FailureKind.conflict) await load();
      rethrow;
    }
  }

  /// Throws an [ApiFailure].
  Future<void> acknowledge() async {
    await _reviews.acknowledge(id);
    await load();
  }

  void _show(ReviewState next) {
    if (!isClosed) emit(next);
  }
}
