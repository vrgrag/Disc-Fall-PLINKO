import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({
    super.key,
    required this.title,
    required this.url,
  });

  final String title;
  final String url;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  double _progress = 0;
  bool _error = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B0620))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int p) {
            if (!mounted) return;
            setState(() {
              _progress = p / 100.0;
            });
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _error = false;
              _errorMessage = '';
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _progress = 1;
            });
          },
          onWebResourceError: (WebResourceError err) {
            if (!mounted) return;
            if (err.isForMainFrame == false) return;
            setState(() {
              _error = true;
              _errorMessage = err.description;
            });
          },
          onNavigationRequest: (NavigationRequest request) {
            final Uri? uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            final String host = uri.host.toLowerCase();
            if (host.endsWith('discfall.com') || host.isEmpty) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );

    unawaited(_loadPage());
  }

  Future<void> _loadPage() async {
    try {
      await _controller.loadRequest(Uri.parse(widget.url));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _errorMessage = 'Failed to load: $e';
      });
    }
  }

  Future<bool> _onPopInvoked() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final NavigatorState navigator = Navigator.of(context);
        final bool allow = await _onPopInvoked();
        if (allow && mounted) {
          navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0620),
        appBar: AppBar(
          title: Text(widget.title),
          backgroundColor: const Color(0xFF120830),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              if (!_error)
                WebViewWidget(controller: _controller)
              else
                _ErrorView(
                  message: _errorMessage,
                  onRetry: () {
                    setState(() {
                      _error = false;
                      _errorMessage = '';
                      _progress = 0;
                    });
                    unawaited(_loadPage());
                  },
                ),
              if (_progress < 1 && !_error)
                LinearProgressIndicator(
                  value: _progress,
                  backgroundColor: Colors.transparent,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF00E5FF),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.cloud_off_rounded,
                color: Colors.white70, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Unable to load page',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message.isEmpty
                  ? 'Please check your internet connection.'
                  : message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7B1FA2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
