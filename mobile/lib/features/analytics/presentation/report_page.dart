import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/widgets/forms.dart';
import '../data/analytics_repository.dart';

/// The clinic's Power BI report. The page gets no token and no data from the app, and cannot leave Power BI's site.
class ReportPage extends StatefulWidget {
  const ReportPage(this.report, {super.key});

  /// Checked with [isReportPage].
  final Uri report;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late final WebViewController _web;
  int _progress = 0;
  bool _hasFailed = false;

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
            // The report loads parts of itself in inner frames.
            final isAllowed =
                uri != null && (request.isMainFrame ? isReportPage(uri) : const {'https', 'about', 'blob'}.contains(uri.scheme));
            return isAllowed ? NavigationDecision.navigate : NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (mounted && (error.isForMainFrame ?? false)) setState(() => _hasFailed = true);
          },
        ),
      )
      ..loadRequest(widget.report);
  }

  @override
  void dispose() {
    // Phones are shared, so the report keeps nothing.
    WebViewCookieManager().clearCookies();
    super.dispose();
  }

  void _load() {
    setState(() => _hasFailed = false);
    _web.loadRequest(widget.report);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reportTitle, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: l10n.refresh, onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: SafeArea(
        child: _hasFailed
            ? ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const ErrorNote(ApiFailure(FailureKind.offline)),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: Text(l10n.retry)),
                ],
              )
            : Column(
                children: [
                  if (_progress < 100) LinearProgressIndicator(value: _progress / 100),
                  Expanded(child: WebViewWidget(controller: _web)),
                ],
              ),
      ),
    );
  }
}
