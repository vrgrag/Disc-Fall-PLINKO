import 'package:flutter/material.dart';

import '../asset_library.dart';
import '../pipeline/alerts_pipe.dart';
import '../pipeline/metric.dart';
import '../pipeline/net_probe.dart';
import '../pipeline/pref_box.dart';
import '../setup/disc_core.dart';
import 'disc_pill_btn.dart';
import 'portal_screen.dart';

// ============================================================
// PermitAsk — push-permission promo shown before the portal.
// ============================================================
// Renders the orientation-aware notification artwork. Accept triggers
// the OS permission dialog; Skip arms the 3-day cooldown. Either way
// the user continues to the portal.
//
// SAFE-AREA NOTE (project brief): horizontal orientation ⇒ NO
// SafeArea because the punch-hole camera inset otherwise shifts the
// horizontal centre and the buttons visibly slide off the artwork's
// central "Accept" plate. Portrait ⇒ SafeArea is fine (notch is
// top, doesn't affect horizontal centring).
// ============================================================

class PermitAsk extends StatefulWidget {
  const PermitAsk({
    super.key,
    required this.box,
    required this.alerts,
    required this.netProbe,
    required this.portalLink,
  });

  final PrefBox box;
  final AlertsPipe alerts;
  final NetProbe netProbe;
  final String portalLink;

  @override
  State<PermitAsk> createState() => _PermitAskState();
}

class _PermitAskState extends State<PermitAsk> {
  bool _working = false;

  @override
  void initState() {
    super.initState();
    Metric.screen('permit_ask');
  }

  Future<void> _accept() async {
    if (_working) return;
    _working = true;
    Metric.event('permit_accept');
    final bool granted = await widget.alerts.askAlertPermission();
    Metric.tag('notif_permission', granted ? 'granted' : 'denied');
    Metric.event(granted ? 'permit_granted' : 'permit_denied');
    if (!granted) {
      await widget.box.writePermitCooldown(_cooldownTarget());
    }
    if (mounted) _forward();
  }

  Future<void> _skip() async {
    if (_working) return;
    _working = true;
    Metric.event('permit_skip');
    Metric.tag('notif_permission', 'skipped');
    await widget.box.writePermitCooldown(_cooldownTarget());
    if (mounted) _forward();
  }

  int _cooldownTarget() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      DiscCore.permitSnoozeSeconds;

  void _forward() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalScreen(
          link: widget.portalLink,
          box: widget.box,
          alerts: widget.alerts,
          netProbe: widget.netProbe,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final Size size = mq.size;
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg = landscape
        ? AssetLibrary.horizontalPermit
        : AssetLibrary.verticalPermit;

    // Width caps prevent full-bleed buttons on landscape / tablets
    // (gray_part_pitfalls.md §18).
    final double acceptWidth = landscape
        ? (size.width * 0.30).clamp(200, 340).toDouble()
        : (size.width * 0.70).clamp(220, 400).toDouble();
    final double skipWidth = landscape
        ? (size.width * 0.22).clamp(150, 260).toDouble()
        : (size.width * 0.50).clamp(180, 320).toDouble();

    // Buttons — perfectly centred horizontally in BOTH orientations.
    final Widget stack = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        DiscPillBtn(
          label: 'ACCEPT',
          width: acceptWidth,
          compact: landscape,
          onTap: _accept,
        ),
        SizedBox(height: landscape ? 10 : 14),
        DiscPillBtn(
          label: 'SKIP',
          width: skipWidth,
          compact: landscape,
          secondary: true,
          onTap: _skip,
        ),
      ],
    );

    // Portrait: buttons sit ~10 % from the bottom, over the "prize
    // trough" region of the artwork.
    // Landscape: horizontally centred without any SafeArea so the
    // notch inset does not shift the visual centre.
    final Widget anchored = landscape
        ? Positioned(
            left: 0,
            right: 0,
            bottom: size.height * 0.10,
            child: Center(child: stack),
          )
        : Positioned(
            left: 0,
            right: 0,
            bottom: size.height * 0.09,
            child: Center(child: stack),
          );

    return Scaffold(
      backgroundColor: const Color(0xFF180B33),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFF180B33)),
          ),
          anchored,
        ],
      ),
    );
  }
}
