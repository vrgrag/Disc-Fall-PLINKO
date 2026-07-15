import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Lightweight in-app WebView used by the native game menu for
/// Privacy Policy / Support pages. It is deliberately minimal — just
/// a WebView and an app-bar back button. Nothing gray-flow-related
/// runs here; the gray shell owns its own `PortalScreen`.
class InfoPage extends StatefulWidget {
  const InfoPage({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<InfoPage> createState() => _InfoPageState();
}

class _InfoPageState extends State<InfoPage> {
  late final WebViewController _controller;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B0620))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => setState(() => _busy = true),
        onPageFinished: (_) => setState(() => _busy = false),
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0620),
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: const Color(0xFF120830),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: <Widget>[
          WebViewWidget(controller: _controller),
          if (_busy)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF9E1B)),
              ),
            ),
        ],
      ),
    );
  }
}
