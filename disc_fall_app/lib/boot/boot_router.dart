import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../asset_library.dart';
import '../core_types/gate_verdict.dart';
import '../core_types/run_lane.dart';
import '../panels/no_link_stage.dart';
import '../panels/permit_ask.dart';
import '../panels/portal_screen.dart';
import '../pipeline/alerts_pipe.dart';
import '../pipeline/gate_courier.dart';
import '../pipeline/metric.dart';
import '../pipeline/net_probe.dart';
import '../pipeline/pref_box.dart';
import '../pipeline/track_hub.dart';
import '../screens/main_menu_screen.dart';

// ============================================================
// BootRouter — loading screen + gray/native decision engine.
// ============================================================
// This is the direct implementation of the state machine documented
// in .cursor/rules/android_gray_guide.md §"Gray Flow State Machine".
// Read that section before altering any branch — the tree is
// intentionally strict.
//
// [FIRST-LAUNCH UX INVARIANT — do not weaken]
// If the device is offline on the very first launch (OneLink install
// with Wi-Fi disabled), `_firstBoot()` short-circuits into
// `_openNoLink()` BEFORE AppsFlyer wakes up. The user sees the
// No-Wi-Fi screen on frame 1; Retry rebuilds this widget which then
// re-runs the full pipeline. This is required by the project brief
// and by android_gray_guide.md §"First-Launch UX Contract".
// ============================================================

class BootRouter extends StatefulWidget {
  const BootRouter({
    super.key,
    required this.box,
    required this.netProbe,
    required this.tracker,
    required this.gate,
    required this.alerts,
  });

  final PrefBox box;
  final NetProbe netProbe;
  final TrackHub tracker;
  final GateCourier gate;
  final AlertsPipe alerts;

  @override
  State<BootRouter> createState() => _BootRouterState();
}

class _BootRouterState extends State<BootRouter>
    with SingleTickerProviderStateMixin {
  double _progress = 0.05;
  bool _routed = false;
  late final AnimationController _dotsCtrl;

  @override
  void initState() {
    super.initState();
    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.alerts.onTokenRotated = _repostToken;
    Metric.screen('loading');
    _drive();
  }

  @override
  void dispose() {
    widget.alerts.onTokenRotated = null;
    _dotsCtrl.dispose();
    super.dispose();
  }

  void _lift(double value) {
    if (mounted) setState(() => _progress = value);
  }

  Future<void> _drive() async {
    await widget.alerts.bootUp();
    _lift(0.2);

    switch (widget.box.currentLane()) {
      case RunLane.native:
        await _openNative(initialLift: 0.4);
        break;
      case RunLane.portal:
        await _resumePortal();
        break;
      case RunLane.unset:
        await _firstBoot();
        break;
    }
  }

  Future<void> _firstBoot() async {
    if (!await widget.netProbe.pingOnline()) {
      _openNoLink();
      return;
    }
    _lift(0.4);

    await widget.tracker.wakeSdk();
    await Future.wait<void>(<Future<void>>[
      widget.tracker.awaitInstallData(),
      widget.tracker.awaitDeepLink(),
    ]);
    _lift(0.7);

    final GateVerdict verdict = await _query();
    if (verdict.approved && verdict.hasPortalUrl) {
      await widget.box.saveLane(RunLane.portal);
      _lift(1.0);
      await _settle();
      _openPortal(verdict.portalUrl!);
    } else {
      await widget.box.saveLane(RunLane.native);
      await _openNative(initialLift: 0.85);
    }
  }

  Future<void> _resumePortal() async {
    if (!await widget.netProbe.pingOnline()) {
      _lift(1.0);
      _openNoLink();
      return;
    }
    _lift(0.4);

    // Pending push URL wins over everything.
    final String? pending = await widget.box.takePendingUrl();
    if (pending != null) {
      Metric.event('route_push_link');
      _lift(1.0);
      await _settle();
      _openPortal(pending);
      return;
    }

    final String? cached = await widget.box.readPortalUrl();

    // If we have a fresh cached URL (not expired), skip the gate call.
    if (cached != null && !widget.box.linkExpired()) {
      Metric.event('route_cached_link');
      _lift(1.0);
      await _settle();
      _openPortal(cached);
      return;
    }

    await widget.tracker.wakeSdk();
    await Future.wait<void>(<Future<void>>[
      widget.tracker.awaitInstallData(seconds: 10),
      widget.tracker.awaitDeepLink(),
    ]);
    _lift(0.7);

    final GateVerdict verdict = await _query();
    _lift(1.0);
    await _settle();

    if (verdict.approved && verdict.hasPortalUrl) {
      _openPortal(verdict.portalUrl!);
    } else if (cached != null) {
      Metric.event('route_cached_link');
      _openPortal(cached);
    } else {
      _openNoLink();
    }
  }

  Future<GateVerdict> _query() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.tracker.assembleGateBody(
      locale: locale,
      pushToken: widget.alerts.token,
    );
    Metric.identify(
      body['af_id']?.toString(),
      tags: <String, String>{
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.gate.ask(body);
  }

  void _repostToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.tracker.assembleGateBody(
      locale: locale,
      pushToken: token,
    );
    widget.gate.ask(body);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  // ── Routing ──

  Future<void> _openNative({required double initialLift}) async {
    Metric.tag('run_mode', 'native');
    Metric.event('route_native');
    _lift(initialLift);
    // Native game is portrait-only.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await _warmGameArt();
    // Best-effort: also hand the launcher menu the saved stats.
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs; // no-op — warms the singleton so MainMenuScreen reads instantly.
    _lift(1.0);
    await _settle();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MainMenuScreen()),
    );
  }

  Future<void> _warmGameArt() async {
    for (final String path in AssetLibrary.gameArt) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _openPortal(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    Metric.tag('run_mode', 'portal');
    Metric.event('route_portal');
    if (widget.box.shouldOfferPermit()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PermitAsk(
            box: widget.box,
            alerts: widget.alerts,
            netProbe: widget.netProbe,
            portalLink: link,
          ),
        ),
      );
    } else {
      // Returning users skip the invite — classify their state so
      // the `notif_permission` tag is never blank in the dashboard.
      Metric.tag(
        'notif_permission',
        widget.box.areAlertsGranted()
            ? 'granted'
            : widget.box.areAlertsOsDenied()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalScreen(
            link: link,
            box: widget.box,
            alerts: widget.alerts,
            netProbe: widget.netProbe,
          ),
        ),
      );
    }
  }

  void _openNoLink() {
    if (_routed || !mounted) return;
    _routed = true;
    Metric.event('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoLinkStage(
          onRetryBuild: (_) => BootRouter(
            box: widget.box,
            netProbe: widget.netProbe,
            tracker: widget.tracker,
            gate: widget.gate,
            alerts: widget.alerts,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? AssetLibrary.horizontalLoad
        : AssetLibrary.verticalLoad;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF180B33),
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              bg,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: const Color(0xFF180B33)),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Colors.transparent, Color(0x99000000)],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(34, 0, 34, 46),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: _dotsCtrl,
                      builder: (BuildContext ctx, _) {
                        final int n = (_dotsCtrl.value * 4).floor() % 4;
                        return Text(
                          'Loading${'.' * n}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                            height: 1.0,
                            shadows: <Shadow>[
                              Shadow(
                                color: Color(0xFFFF9E1B),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _ProgressPill(value: _progress),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressPill extends StatelessWidget {
  const _ProgressPill({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext ctx, BoxConstraints c) {
        return Container(
          height: 22,
          decoration: BoxDecoration(
            color: const Color(0x66000000),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withOpacity(0.85),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFFFF9E1B).withOpacity(0.55),
                blurRadius: 18,
              ),
            ],
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFFFFD24C), Color(0xFFFF7A00)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
      },
    );
  }
}
