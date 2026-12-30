import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../settings/preferences.dart';

Future<void> _outside(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Opens a web page inside GudVib. On the web the person is already in a
/// browser, so it opens a tab.
Future<void> openLink(BuildContext context, Uri uri) async {
  final phone =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  final ownBrowser = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(preferencesProvider).ownBrowser;
  if (!phone || !ownBrowser) {
    await _outside(uri);
    return;
  }
  await Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => BrowserScreen(uri)));
}

/// GudVib's browser: the address in clear, whether it is protected, and a way
/// out to the phone's own browser.
class BrowserScreen extends StatefulWidget {
  const BrowserScreen(this.start, {super.key});

  final Uri start;

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  late final WebViewController _web;
  late Uri _at = widget.start;
  var _title = '';
  var _progress = 0;
  var _back = false;
  var _forward = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) => _update(() => _progress = value),
          onPageStarted: (url) => _update(() {
            _at = Uri.tryParse(url) ?? _at;
            _title = '';
            _failed = false;
          }),
          onPageFinished: (_) => _refresh(),
          onUrlChange: (_) => _refresh(),
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              _update(() => _failed = true);
            }
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            if (const {'http', 'https', 'about'}.contains(uri.scheme)) {
              return NavigationDecision.navigate;
            }
            // A page may open the mail or phone app, nothing else.
            if (const {'mailto', 'tel'}.contains(uri.scheme)) _outside(uri);
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(widget.start);
  }

  void _update(VoidCallback change) {
    if (mounted) setState(change);
  }

  Future<void> _refresh() async {
    final back = await _web.canGoBack();
    final forward = await _web.canGoForward();
    final title = await _web.getTitle();
    final url = await _web.currentUrl();
    _update(() {
      _back = back;
      _forward = forward;
      _title = title ?? '';
      _at = Uri.tryParse(url ?? '') ?? _at;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final secure = _at.scheme == 'https';
    const white = Colors.white;
    return PopScope(
      // The back gesture goes back a page before leaving.
      canPop: !_back,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _web.goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          foregroundColor: white,
          flexibleSpace: DecoratedBox(
            decoration: BoxDecoration(
              gradient: brandGradient(Brightness.light),
            ),
          ),
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          titleSpacing: 0,
          title: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              spacing: 8,
              children: [
                Icon(
                  secure ? Icons.lock : Icons.lock_open,
                  size: 16,
                  color: secure ? white : const Color(0xFFFFD45C),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _title.isEmpty ? _at.host : _title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: white, fontSize: 14),
                      ),
                      Text(
                        secure ? _at.host : '${_at.host} · ${l10n.notSecure}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: white, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: l10n.retry,
              icon: const Icon(Icons.refresh),
              onPressed: _web.reload,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: _progress < 100
                ? LinearProgressIndicator(
                    value: _progress / 100,
                    minHeight: 3,
                    color: const Color(0xFF12B5D6),
                  )
                : const SizedBox(height: 3),
          ),
        ),
        body: _failed
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: Spacing.m,
                  children: [
                    const Icon(Icons.wifi_off, size: 48),
                    Text(l10n.pageError),
                    FilledButton(
                      onPressed: _web.reload,
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              )
            : WebViewWidget(controller: _web),
        bottomNavigationBar: BottomAppBar(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back),
                onPressed: _back ? _web.goBack : null,
              ),
              IconButton(
                tooltip: l10n.browserForward,
                icon: const Icon(Icons.arrow_forward),
                onPressed: _forward ? _web.goForward : null,
              ),
              IconButton(
                tooltip: l10n.inviteCopy,
                icon: const Icon(Icons.link),
                onPressed: () => Clipboard.setData(ClipboardData(text: '$_at')),
              ),
              IconButton(
                tooltip: l10n.browserOutside,
                icon: const Icon(Icons.open_in_browser),
                onPressed: () => _outside(_at),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
