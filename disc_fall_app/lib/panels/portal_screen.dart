import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../pipeline/alerts_pipe.dart';
import '../pipeline/metric.dart';
import '../pipeline/net_probe.dart';
import '../pipeline/pref_box.dart';
import '../pipeline/spoof_client.dart';
import 'no_link_stage.dart';

// ============================================================
// PortalScreen — immersive full-screen WebView (gray content).
// ============================================================
// Hosts the content link with: device-authentic User-Agent, both
// orientations, immersive system UI, external-scheme hand-off,
// redirect-loop recovery, live connectivity guard, warm push URL
// loading, native file uploads via MethodChannel, third-party
// cookies, media autoplay, and safe-area / keyboard JS fixes.
// ============================================================

class PortalScreen extends StatefulWidget {
  const PortalScreen({
    super.key,
    required this.link,
    required this.box,
    required this.alerts,
    required this.netProbe,
  });

  final String link;
  final PrefBox box;
  final AlertsPipe alerts;
  final NetProbe netProbe;

  @override
  State<PortalScreen> createState() => _PortalScreenState();
}

class _PortalScreenState extends State<PortalScreen>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _offlineShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  bool _offerReached = false;
  bool _pageHadError = false;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  // [FINGERPRINT] MUST match the channel name registered on the
  // Kotlin side (MainActivity.kt → `channelName`). Rename atomically.
  static const MethodChannel _uploadChannel =
      MethodChannel('discfall/media_pick');

  // Cashier / register / login URL classifiers (mirror the JS probe
  // below so SPA route changes and full-page loads report the same
  // funnel semantics).
  static final RegExp _depositRx = RegExp(
      r'(deposit|cashier|top.?up|replenish|payment|checkout|wallet|пополн|депозит|касс|оплат|внести|платеж)',
      caseSensitive: false);
  static final RegExp _registerRx = RegExp(
      r'(sign.?up|regist|create.?account|onboarding|регистрац|зарегистр)',
      caseSensitive: false);
  static final RegExp _loginRx = RegExp(
      r'(sign.?in|log.?in|log.?on|/auth\b|authoriz|войти|вход|авториз)',
      caseSensitive: false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();
    Metric.screen('portal');
    Metric.event('portal_open');
    _buildController();

    widget.alerts.onDeepLink = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    _connSub = widget.netProbe.stream.listen(
      (List<ConnectivityResult> r) {
        if (r.isNotEmpty &&
            r.every((ConnectivityResult e) => e == ConnectivityResult.none)) {
          _openOffline();
        }
      },
    );
  }

  void _enterImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enterImmersive();
      Metric.event('portal_foreground');
    } else if (state == AppLifecycleState.paused) {
      Metric.event('portal_background');
    }
  }

  void _buildController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(discNet.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..addJavaScriptChannel(
        'DfProbe',
        onMessageReceived: (JavaScriptMessage m) => _onWebSignal(m.message),
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          _pageHadError = false;
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _pruneSiteSafeArea();
          _wireKeyboardScroll();
          _installProbe();
          _trackPage(url);
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          _pageHadError = true;
          final String d = err.description.toLowerCase();
          final bool loop = d.contains('too_many_redirects') ||
              d.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;

          final String reason = _classifyError(err);
          final String failed = _lastMainFrame ?? widget.link;
          final String host = Uri.tryParse(failed)?.host ?? '';
          Metric.event('portal_error');
          Metric.tag('portal_error_reason', reason);
          Metric.tag(
              'portal_last_error', '${err.errorCode}:${err.description}');
          if (host.isNotEmpty) Metric.tag('portal_error_host', host);
          if (!_offerReached) {
            Metric.event('portal_offer_unreachable');
            Metric.tag('offer_reached', 'false');
            Metric.tag('offer_unreachable_reason', reason);
          } else {
            Metric.event('portal_error_after_load');
          }

          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          // Cover the WebView with our spinner IMMEDIATELY so the
          // Android built-in error page never becomes visible while
          // we're deciding whether to flip to NoLinkStage
          // (gray_part_pitfalls.md §4).
          if (mounted) setState(() => _spinner = true);

          final bool dnsOrDisconnect = d.contains('name_not_resolved') ||
              d.contains('err_name_not_resolved') ||
              d.contains('internet_disconnected') ||
              d.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21 ||
              err.errorCode == -2 ||
              err.errorCode == -6;
          if (dnsOrDisconnect) {
            _openOffline();
          } else {
            _guardOffline();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inShell = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inShell.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          Metric.event('portal_external');
          Metric.tag('portal_external_scheme', uri.scheme);
          _openExternally(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.link));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    // Inline autoplay (TZ §19).
    a.setMediaPlaybackRequiresUserGesture(false);

    // Protected media / DRM etc. auto-grant (TZ §20).
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    // Native file chooser via MethodChannel (TZ §22 + no
    // file_picker dependency, per gray_part_pitfalls.md §1).
    a.setOnShowFileSelector(_pickFiles);

    // Third-party cookies for OAuth / payment redirects (TZ §17-18).
    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _uploadChannel
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _openExternally(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _guardOffline() async {
    if (_offlineShown) return;
    final bool online = await widget.netProbe.pingOnline();
    if (online) return;
    _openOffline();
  }

  void _openOffline() {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    final String current = _lastMainFrame ?? widget.link;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoLinkStage(
          onRetryBuild: (_) => PortalScreen(
            link: current,
            box: widget.box,
            alerts: widget.alerts,
            netProbe: widget.netProbe,
          ),
        ),
      ),
    );
  }

  // Keyboard scroll fix — visualViewport + `behavior:'auto'` + single
  // delayed pass (see gray_part_pitfalls.md §3 / android_gray_guide.md §1).
  void _wireKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if (window.__dfKbFix) return; window.__dfKbFix = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  // Safe-area CSS: overwrite CSS variables ONLY, never touch
  // `html/body/#app/#root` horizontal padding (see
  // .cursor/rules/webview_safe_area_injection.mdc).
  void _pruneSiteSafeArea() {
    _web.runJavaScript(r'''
(function(){
  if(window.__dfSa) return; window.__dfSa=true;
  var ID='__df_sa';
  var CSS=':root{--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){ if(!window.visualViewport)return false; return window.visualViewport.height<window.innerHeight*0.75; }
  function apply(){
    if(kbOpen())return;
    var head=document.head||document.documentElement; if(!head)return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn]; history[fn]=function(){var r=o.apply(this,arguments); setTimeout(apply,80); setTimeout(apply,400); return r;};
  });
  window.addEventListener('popstate',function(){setTimeout(apply,80);});
  setInterval(apply,2500);
})();
''');
  }

  // ── Metric funnel: native page tracking ─────────────────────

  void _trackPage(String url) {
    final Uri? uri = Uri.tryParse(url);
    final String label = uri == null ? url : '${uri.host}${uri.path}';
    Metric.screenName('portal:$label');
    Metric.event('portal_page');
    Metric.tag('portal_last_url', url);
    if (!_offerReached && !_pageHadError) {
      _offerReached = true;
      Metric.event('portal_offer_reached');
      Metric.tag('offer_reached', 'true');
      if (uri?.host != null) Metric.tag('offer_host', uri!.host);
    }
    if (_depositRx.hasMatch(url)) {
      Metric.event('portal_cashier_page');
      Metric.tag('reached_cashier', 'true');
    }
    _trackAuth(url);
  }

  void _trackAuth(String url) {
    if (_registerRx.hasMatch(url)) {
      Metric.event('portal_register_page');
      Metric.tag('reached_register', 'true');
    } else if (_loginRx.hasMatch(url)) {
      Metric.event('portal_login_page');
      Metric.tag('reached_login', 'true');
    }
  }

  static String _classifyError(WebResourceError err) {
    final String d = err.description.toLowerCase();
    final int c = err.errorCode;
    if (d.contains('connection_refused') ||
        d.contains('connection refused')) return 'connection_refused';
    if (d.contains('too_many_redirects') ||
        d.contains('too many redirects')) return 'redirect_loop';
    if (d.contains('name_not_resolved') ||
        d.contains('address_unreachable') ||
        d.contains('unknownhost') ||
        c == -2) return 'dns_unresolved';
    if (d.contains('timed out') || d.contains('timeout') || c == -8) {
      return 'timeout';
    }
    if (d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        c == -6) return 'no_network';
    if (d.contains('connection_reset')) return 'connection_reset';
    if (d.contains('connection_closed') || d.contains('empty_response')) {
      return 'connection_closed';
    }
    if (d.contains('ssl') || d.contains('cert') || c == -11) {
      return 'ssl_error';
    }
    if (d.contains('blocked')) return 'blocked';
    return 'other';
  }

  // ── Metric funnel: in-page JS probe ────────────────────────

  void _installProbe() {
    _web.runJavaScript(r'''
(function(){
  if (window.__dfProbe) return; window.__dfProbe = true;
  function send(t){ try { DfProbe.postMessage(t); } catch(e){} }
  var DEP=/(deposit|cashier|top.?up|add funds|replenish|payment|pay now|checkout|withdraw|пополн|депозит|касс|оплат|внести|вывод|платеж)/i;
  var REG=/(sign.?up|regist|create.?account|регистрац|зарегистр)/i;
  var LOG=/(sign.?in|log.?in|log.?on|войти|вход|авториз)/i;
  var lastPath='';
  function reportPath(){ var p=location.pathname+location.search; if(p!==lastPath){ lastPath=p; send('path:'+p);} }
  reportPath();
  ['pushState','replaceState'].forEach(function(fn){ var o=history[fn]; history[fn]=function(){ var r=o.apply(this,arguments); setTimeout(reportPath,60); return r; }; });
  window.addEventListener('popstate',function(){ setTimeout(reportPath,60); });
  document.addEventListener('click',function(e){
    try{ var el=e.target;
      for(var i=0;i<4&&el;i++){
        var t=((el.innerText||el.value||(el.getAttribute&&el.getAttribute('aria-label'))||'')+'').trim();
        if(t){ if(DEP.test(t)){send('deposit_click:'+t.slice(0,60));return;}
               if(REG.test(t)){send('register_click:'+t.slice(0,60));return;}
               if(LOG.test(t)){send('login_click:'+t.slice(0,60));return;} }
        el=el.parentElement;
      }
    }catch(x){}
  },true);
  document.addEventListener('submit',function(e){
    try{ var f=e.target;
      var pw=f.querySelectorAll?f.querySelectorAll('input[type="password"]'):[];
      var blob=((f.innerText||'')+' '+(f.getAttribute('action')||'')+' '+(f.className||''));
      var confirm=f.querySelector&&(f.querySelector('input[name*="confirm" i]')||f.querySelector('input[name*="repeat" i]'));
      if(pw&&pw.length>=2){send('auth_submit:register');return;}
      if(pw&&pw.length===1){ send('auth_submit:'+((confirm||REG.test(blob))?'register':'login')); return; }
      if(REG.test(blob)){send('auth_submit:register');return;}
      if(LOG.test(blob)){send('auth_submit:login');return;}
      send('form_submit');
    }catch(x){ send('form_submit'); }
  },true);
})();
''');
  }

  void _onWebSignal(String raw) {
    final int i = raw.indexOf(':');
    final String type = i < 0 ? raw : raw.substring(0, i);
    final String data = i < 0 ? '' : raw.substring(i + 1);
    switch (type) {
      case 'path':
        Metric.event('portal_spa_route');
        Metric.tag('portal_last_path', data);
        if (_depositRx.hasMatch(data)) {
          Metric.event('portal_cashier_page');
          Metric.tag('reached_cashier', 'true');
        }
        _trackAuth(data);
        break;
      case 'deposit_click':
        Metric.event('portal_deposit_click');
        Metric.tag('deposit_intent', 'true');
        if (data.isNotEmpty) Metric.tag('deposit_label', data);
        break;
      case 'register_click':
        Metric.event('portal_register_click');
        Metric.tag('register_intent', 'true');
        break;
      case 'login_click':
        Metric.event('portal_login_click');
        Metric.tag('login_intent', 'true');
        break;
      case 'auth_submit':
        if (data == 'register') {
          Metric.event('portal_register_submit');
          Metric.tag('attempted_register', 'true');
        } else {
          Metric.event('portal_login_submit');
          Metric.tag('attempted_login', 'true');
        }
        break;
      case 'form_submit':
        Metric.event('portal_form_submit');
        break;
    }
  }

  Future<void> _stepBack() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connSub?.cancel();
    widget.alerts.onDeepLink = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _stepBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // SafeArea(bottom:false, top:true) keeps a safe zone
            // around the camera cutout in BOTH orientations
            // (top in portrait, side in landscape). Bottom is 0
            // because the keyboard is handled by JS scroll, not by
            // Flutter resizing the WebView.
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinner && !landscape)
              const ColoredBox(
                color: Color(0xCC180B33),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFFFF9E1B),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
