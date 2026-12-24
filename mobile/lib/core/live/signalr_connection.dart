import 'package:signalr_netcore/signalr_client.dart';

import '../config/app_config.dart';
import '../contracts/json.dart';
import '../session/session_manager.dart';
import 'live_service.dart';

/// A real SignalR connection. It uses WebSockets, or long polling where those are blocked.
class SignalRConnection implements LiveConnection {
  SignalRConnection(AppConfig config, SessionManager session, this._hub)
    : _connection = HubConnectionBuilder()
          .withUrl(
            '${config.apiBaseUrl.replaceFirst(RegExp(r'/api$'), '')}/hubs/${_hub.name}',
            options: HttpConnectionOptions(accessTokenFactory: () async => await session.accessToken() ?? '', requestTimeout: 15000),
          )
          .build();

  final LiveHub _hub;
  final HubConnection _connection;

  @override
  Future<void> start({required void Function(String name, Json data) onEvent, required void Function() onClosed}) async {
    for (final name in _hub.events) {
      _connection.on(name, (arguments) {
        if (arguments?.firstOrNull case final Map<dynamic, dynamic> data) onEvent(name, Json.from(data));
      });
    }
    _connection.onclose(({error}) => onClosed());
    await _connection.start();
  }

  @override
  Future<void> stop() => _connection.stop();
}
