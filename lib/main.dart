import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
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
  late final WebViewController _controller;
  int _selectedIndex = 0;
  int _loadingProgress = 0;
  String? _errorMessage;
  bool _canGoBack = false;

  YoSite get _selectedSite => yoSites[_selectedIndex];

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() {
              _loadingProgress = progress;
            });
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _errorMessage = null;
              _loadingProgress = 0;
            });
            _refreshNavigationState();
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _loadingProgress = 100;
            });
            _refreshNavigationState();
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() {
              _errorMessage = 'Unable to load ${_selectedSite.name}.';
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(_selectedSite.url));
  }

  Future<void> _refreshNavigationState() async {
    final canGoBack = await _controller.canGoBack();
    if (!mounted) return;
    setState(() {
      _canGoBack = canGoBack;
    });
  }

  void _selectSite(int index) {
    if (index == _selectedIndex) {
      _controller.loadRequest(Uri.parse(yoSites[index].url));
      return;
    }
    setState(() {
      _selectedIndex = index;
      _errorMessage = null;
      _loadingProgress = 0;
      _canGoBack = false;
    });
    _controller.loadRequest(Uri.parse(yoSites[index].url));
  }

  Future<void> _goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      await _refreshNavigationState();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_selectedSite.name),
        actions: [
          IconButton(
            tooltip: 'Back',
            onPressed: _canGoBack ? _goBack : null,
            icon: const Icon(Icons.arrow_back),
          ),
          IconButton(
            tooltip: 'Home',
            onPressed: () =>
                _controller.loadRequest(Uri.parse(_selectedSite.url)),
            icon: const Icon(Icons.home_outlined),
          ),
          IconButton(
            tooltip: 'Reload',
            onPressed: _controller.reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loadingProgress < 100)
            LinearProgressIndicator(value: _loadingProgress / 100),
          if (_errorMessage != null)
            _LoadError(
              message: _errorMessage!,
              onRetry: () =>
                  _controller.loadRequest(Uri.parse(_selectedSite.url)),
            ),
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
