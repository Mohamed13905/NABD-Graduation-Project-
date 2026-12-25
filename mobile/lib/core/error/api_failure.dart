import 'dart:io';

import 'package:dio/dio.dart';

import '../l10n/generated/app_localizations.dart';

enum FailureKind { offline, timeout, unauthorized, forbidden, notFound, conflict, validation, rateLimited, unavailable, unexpected }

/// The one error type the network layer throws. Server errors are RFC 7807 ProblemDetails with a stable [code].
class ApiFailure implements Exception {
  const ApiFailure(this.kind, {this.status, this.code, this.detail, this.fieldErrors = const {}, this.retryAfter});

  factory ApiFailure.fromDio(DioException e) {
    final inner = e.error;
    if (inner is ApiFailure) return inner;
    final response = e.response;
    if (response != null) return ApiFailure._fromResponse(response);
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const ApiFailure(FailureKind.timeout),
      DioExceptionType.connectionError => const ApiFailure(FailureKind.offline),
      _ => ApiFailure(inner is IOException ? FailureKind.offline : FailureKind.unexpected),
    };
  }

  factory ApiFailure._fromResponse(Response<dynamic> response) {
    final status = response.statusCode ?? 0;
    final body = response.data;
    final problem = body is Map ? body : const <String, dynamic>{};
    final errors = problem['errors'];
    final retryAfter = int.tryParse(response.headers.value('retry-after') ?? '');
    return ApiFailure(
      switch (status) {
        400 || 413 || 422 => FailureKind.validation,
        401 => FailureKind.unauthorized,
        403 => FailureKind.forbidden,
        404 => FailureKind.notFound,
        409 => FailureKind.conflict,
        429 => FailureKind.rateLimited,
        502 || 503 || 504 => FailureKind.unavailable,
        _ => FailureKind.unexpected,
      },
      status: status,
      code: problem['code'] as String?,
      detail: problem['detail'] as String?,
      fieldErrors: {
        if (errors is Map)
          for (final MapEntry(:key, :value) in errors.entries)
            if (value is List) '$key': value.map((m) => '$m').toList(),
      },
      retryAfter: retryAfter == null ? null : Duration(seconds: retryAfter),
    );
  }

  final FailureKind kind;
  final int? status;

  /// The server's stable code, such as `review.stale`.
  final String? code;

  /// The server's own explanation. It is in English only, so show [message] in Arabic.
  final String? detail;

  /// Messages per request field, from a validation error.
  final Map<String, List<String>> fieldErrors;
  final Duration? retryAfter;

  /// What to show the user.
  String message(L10n l10n) {
    final known = switch (code) {
      'auth.invalid' => l10n.errorBadLogin,
      'otp.invalid' => l10n.errorBadCode,
      'user.email_unconfirmed' => l10n.errorUnconfirmed,
      'user.inactive' => l10n.errorInactive,
      'clinic.not_found' => l10n.errorClinicNotFound,
      'conversation.ended' => l10n.errorEnded,
      'conversation.ai_unavailable' => l10n.errorAiUnavailable,
      'file.type' => l10n.errorFileType,
      'file.size' => l10n.errorFileSize,
      'file.picker' => l10n.errorPicker,
      'article.cover_size' => l10n.errorCoverSize,
      'review.stale' => l10n.errorReviewStale,
      'review.not_pending' => l10n.errorReviewDecided,
      'review.no_ai_response' => l10n.noAiResponse,
      'review.assigned' => l10n.errorReviewAssigned,
      'physio.no_booking' => l10n.errorPhysioBooking,
      'physio.not_therapist' => l10n.errorPhysioTherapist,
      'physio.patient_not_booked' => l10n.errorPhysioPatient,
      'physio.prescription_not_found' || 'physio.prescription_inactive' => l10n.errorPhysioInactive,
      'physio.confirmed' => l10n.errorPhysioConfirmed,
      'mic.denied' => l10n.errorMicDenied,
      'mic.unavailable' => l10n.errorMic,
      'voice.short' => l10n.errorVoiceShort,
      'voice.play' => l10n.errorVoicePlay,
      'camera.denied' => l10n.errorCameraDenied,
      'camera.unavailable' => l10n.errorCamera,
      'message.thread_not_found' => l10n.errorThread,
      'file.no_app' => l10n.errorNoApp,
      'appointment.slot_taken' || 'appointment.slot_invalid' || 'appointment.past' => l10n.errorSlotTaken,
      'appointment.patient_busy' => l10n.errorPatientBusy,
      'appointment.in_queue' => l10n.errorInQueue,
      'appointment.closed' => l10n.errorClosed,
      'appointment.hold_expired' => l10n.errorHoldExpired,
      'queue.too_early' => l10n.errorQueueEarly,
      'queue.wrong_day' || 'queue.not_confirmed' => l10n.errorQueueDay,
      'queue.busy' => l10n.errorQueueBusy,
      'queue.empty' => l10n.queueEmpty,
      'queue.invalid_step' => l10n.errorQueueMoved,
      'specialty.not_bookable' => l10n.errorNotBookable,
      'conversation.no_appointment_request' => l10n.errorNoRequest,
      'patient.phone_required' => l10n.phoneNeeded,
      'phone.invalid' => l10n.phoneInvalid,
      'payment.method_unavailable' => l10n.payNoMethods,
      'payment.provider_unavailable' => l10n.errorPayment,
      _ => null,
    };
    if (known != null) return known;
    if (l10n.localeName == 'en') {
      if (fieldErrors.isNotEmpty) return fieldErrors.values.expand((m) => m).join('\n');
      if (detail != null) return detail!;
    }
    return switch (kind) {
      FailureKind.offline => l10n.errorOffline,
      FailureKind.timeout => l10n.errorTimeout,
      FailureKind.unauthorized => l10n.errorUnauthorized,
      FailureKind.forbidden => l10n.errorForbidden,
      FailureKind.notFound => l10n.errorNotFound,
      FailureKind.conflict => l10n.errorConflict,
      FailureKind.validation => l10n.errorValidation,
      FailureKind.rateLimited => l10n.errorRateLimited,
      FailureKind.unavailable => l10n.errorUnavailable,
      FailureKind.unexpected => l10n.errorUnexpected,
    };
  }

  @override
  String toString() => 'ApiFailure(${kind.name}, status: $status, code: $code)';
}
