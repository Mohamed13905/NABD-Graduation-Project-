import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';

/// Whether Paymob is sending the patient back to the clinic's website. This only closes the page:
/// the address also says "success", and that is ignored, because anyone can write it.
bool isPaymentReturn(Uri uri, String paymentId) {
  if (uri.host == 'paymob.com' || uri.host.endsWith('.paymob.com')) return false;
  try {
    return uri.queryParameters['merchant_order_id'] == 'nabd-${paymentId.replaceAll('-', '').toLowerCase()}';
  } on FormatException {
    return false;
  }
}

/// Banks show their own check on their own address, so any https page may open, and nothing else.
bool mayOpen(Uri uri) => const {'https', 'about', 'data', 'blob'}.contains(uri.scheme);

/// Paymob's page. Card details go straight to it: the app has no channel into it and reads nothing from it.
class CheckoutView extends StatefulWidget {
  const CheckoutView({super.key, required this.url, required this.paymentId});

  /// From the server.
  final String url;
  final String paymentId;

  @override
  State<CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<CheckoutView> {
  late final WebViewController _web;
  int _progress = 0;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null || _closeOnReturn(uri) || !mayOpen(uri)) return NavigationDecision.prevent;
            return NavigationDecision.navigate;
          },
          // Android does not announce every redirect above.
          onUrlChange: (change) {
            if (Uri.tryParse(change.url ?? '') case final uri?) _closeOnReturn(uri);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  void dispose() {
    // Phones are shared, so the payment page keeps nothing.
    WebViewCookieManager().clearCookies();
    super.dispose();
  }

  bool _closeOnReturn(Uri uri) {
    if (!isPaymentReturn(uri, widget.paymentId)) return false;
    if (!_closed && mounted) {
      _closed = true;
      Navigator.of(context).pop();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(L10n.of(context).securePayment)),
    body: SafeArea(
      child: Column(
        children: [
          if (_progress < 100) LinearProgressIndicator(value: _progress / 100),
          Expanded(child: WebViewWidget(controller: _web)),
        ],
      ),
    ),
  );
}

/// Stands in for Paymob in demo data.
class DemoCheckoutPage extends StatelessWidget {
  const DemoCheckoutPage({super.key, required this.paymentId});

  final String paymentId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => SubmitCubit(),
    child: Builder(
      builder: (context) {
        final l10n = L10n.of(context);
        final submit = context.watch<SubmitCubit>();
        Future<void> finish(bool success) async {
          final api = context.read<ApiClient>();
          if (await submit.run(() => api.post('/demo/payments/$paymentId', noBody, body: {'success': success})) && context.mounted) {
            Navigator.of(context).pop();
          }
        }

        return Scaffold(
          appBar: AppBar(title: Text(l10n.demoPayment)),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Note(l10n.demoPaymentBody),
                const SizedBox(height: 20),
                FilledButton(onPressed: submit.state.busy ? null : () => finish(true), child: Text(l10n.demoPay)),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: submit.state.busy ? null : () => finish(false), child: Text(l10n.demoFail)),
              ],
            ),
          ),
        );
      },
    ),
  );
}
