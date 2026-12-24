import 'package:flutter/foundation.dart';

import '../../../core/contracts/json.dart';
import '../../../core/contracts/notification_dtos.dart';
import '../../../core/network/api_client.dart';

/// The signed-in user's own notifications.
class NotificationRepository {
  NotificationRepository(this._api);

  final ApiClient _api;
  final _changes = ValueNotifier(0);

  /// Changes when one arrives or is read.
  Listenable get changes => _changes;

  void refresh() => _changes.value++;

  Future<NotificationListDto> list() => _api.get('/notifications', (j) => NotificationListDto.fromJson(j as Json));

  Future<void> markRead(String id) async {
    await _api.post('/notifications/$id/read', noBody);
    refresh();
  }

  void dispose() => _changes.dispose();
}
