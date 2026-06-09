import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

const String _appVersion = '1.0.0';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YoEntranceApp());
}

class YoSite {
  const YoSite({required this.name, required this.url, required this.icon});

  final String name;
  final String url;
  final IconData icon;
}

const List<YoSite> yoSites = [
  YoSite(name: 'Show', url: 'https://979687.xyz/', icon: Icons.auto_awesome),
  YoSite(
    name: 'Life',
    url: 'https://life.979687.xyz/',
    icon: Icons.view_kanban_outlined,
  ),
  YoSite(
    name: 'Board',
    url: 'https://board.979687.xyz/',
    icon: Icons.draw_outlined,
  ),
  YoSite(
    name: 'Blog',
    url: 'https://blog.979687.xyz/',
    icon: Icons.article_outlined,
  ),
];

class YoEntranceApp extends StatelessWidget {
  const YoEntranceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yo Entrance',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff1f7a6a),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const EntranceShell(),
    );
  }
}

class EntranceShell extends StatefulWidget {
  const EntranceShell({super.key});

  @override
  State<EntranceShell> createState() => _EntranceShellState();
}

class _EntranceShellState extends State<EntranceShell> {
  // One controller per site, kept alive behind an IndexedStack so switching
  // tabs preserves login state, scroll position and in-progress input.
  late final List<_SiteTab> _tabs;
  int _selectedIndex = 0;

  _SiteTab get _activeTab => _tabs[_selectedIndex];

  @override
  void initState() {
    super.initState();
    // Android WebView persists cookies to disk by default, so sessions
    // (yophon_session / yophon_life_session) survive app restarts. We only
    // flush on pause and never clear them.
    _tabs = [for (final site in yoSites) _SiteTab(site: site)];
    for (var i = 0; i < _tabs.length; i++) {
      _initController(i);
    }
  }

  void _initController(int index) {
    final tab = _tabs[index];
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel(
        'YoBridge',
        onMessageReceived: (message) => _handleBridge(index, message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => tab.loadingProgress = progress);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              tab.errorMessage = null;
              tab.loadingProgress = 0;
            });
            _refreshNavigationState(index);
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => tab.loadingProgress = 100);
            _refreshNavigationState(index);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() => tab.errorMessage = 'Unable to load ${tab.site.name}.');
          },
        ),
      )
      ..loadRequest(Uri.parse(tab.site.url));
    tab.controller = controller;
  }

  Future<void> _refreshNavigationState(int index) async {
    final tab = _tabs[index];
    final canGoBack = await tab.controller.canGoBack();
    if (!mounted) return;
    setState(() => tab.canGoBack = canGoBack);
  }

  void _selectSite(int index) {
    if (index == _selectedIndex) {
      // Tapping the active tab again returns it to its site home.
      _activeTab.controller.loadRequest(Uri.parse(_activeTab.site.url));
      return;
    }
    setState(() => _selectedIndex = index);
  }

  Future<void> _goBackOrExit() async {
    final tab = _activeTab;
    if (await tab.controller.canGoBack()) {
      await tab.controller.goBack();
      await _refreshNavigationState(_selectedIndex);
      return;
    }
    // At a site root: jump back to Show rather than leaving immediately.
    if (_selectedIndex != 0) {
      setState(() => _selectedIndex = 0);
      return;
    }
    if (!mounted) return;
    await SystemNavigator.pop();
  }

  Future<void> _reloadActive() async {
    await _activeTab.controller.reload();
  }

  // ---- JS Bridge -----------------------------------------------------------
  // Web pages call:
  //   YoBridge.postMessage(JSON.stringify({ action, payload, callbackId }))
  // and may define window.YoBridgeCallback(callbackId, resultJson) to receive
  // the result.
  Future<void> _handleBridge(int index, String raw) async {
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final action = msg['action'] as String?;
    final payload = msg['payload'];
    final callbackId = msg['callbackId'] as String?;

    Object? result;
    var ok = true;
    try {
      switch (action) {
        case 'share':
          final text = _stringField(payload, 'text');
          final url = _stringField(payload, 'url');
          final parts = [text, url].where((s) => s != null && s.isNotEmpty);
          await SharePlus.instance.share(ShareParams(text: parts.join('\n')));
          break;
        case 'haptic':
          await HapticFeedback.mediumImpact();
          break;
        case 'toast':
          _showToast(_stringField(payload, 'text') ?? '');
          break;
        case 'switchTab':
          final name = (_stringField(payload, 'name') ?? '').toLowerCase();
          final target = yoSites.indexWhere((s) => s.name.toLowerCase() == name);
          if (target >= 0 && mounted) setState(() => _selectedIndex = target);
          break;
        case 'getInfo':
          result = {'platform': 'android', 'appVersion': _appVersion};
          break;
        default:
          ok = false;
          result = 'unknown action: $action';
      }
    } catch (e) {
      ok = false;
      result = e.toString();
    }

    if (callbackId != null) {
      await _invokeCallback(index, callbackId, ok, result);
    }
  }

  Future<void> _invokeCallback(
    int index,
    String callbackId,
    bool ok,
    Object? result,
  ) async {
    final body = jsonEncode({'ok': ok, 'result': result});
    final cbId = jsonEncode(callbackId);
    await _tabs[index].controller.runJavaScript(
          'window.YoBridgeCallback && window.YoBridgeCallback($cbId, $body)',
        );
  }

  String? _stringField(Object? payload, String key) {
    if (payload is Map && payload[key] != null) return payload[key].toString();
    return null;
  }

  void _showToast(String text) {
    if (!mounted || text.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tab = _activeTab;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _goBackOrExit();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(tab.site.name),
          actions: [
            IconButton(
              tooltip: 'Home',
              onPressed: () =>
                  tab.controller.loadRequest(Uri.parse(tab.site.url)),
              icon: const Icon(Icons.home_outlined),
            ),
            IconButton(
              tooltip: 'Reload',
              onPressed: _reloadActive,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            for (var i = 0; i < _tabs.length; i++) _SiteView(tab: _tabs[i]),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _selectSite,
          destinations: [
            for (final site in yoSites)
              NavigationDestination(
                icon: Icon(site.icon),
                selectedIcon: Icon(site.icon, fill: 1),
                label: site.name,
              ),
          ],
        ),
      ),
    );
  }
}

class _SiteTab {
  _SiteTab({required this.site});

  final YoSite site;
  late WebViewController controller;
  int loadingProgress = 0;
  String? errorMessage;
  bool canGoBack = false;
}

class _SiteView extends StatelessWidget {
  const _SiteView({required this.tab});

  final _SiteTab tab;

  @override
  Widget build(BuildContext context) {
    // WebView fills the viewport and handles its own scrolling. We deliberately
    // do NOT wrap it in a RefreshIndicator/ListView: that steals the gesture
    // and breaks in-page scrolling. Use the toolbar reload button instead.
    return Stack(
      children: [
        WebViewWidget(controller: tab.controller),
        if (tab.loadingProgress < 100)
          LinearProgressIndicator(value: tab.loadingProgress / 100),
        if (tab.errorMessage != null)
          _LoadError(
            message: tab.errorMessage!,
            onRetry: () => tab.controller.loadRequest(Uri.parse(tab.site.url)),
          ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colorScheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 44,
                color: colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
