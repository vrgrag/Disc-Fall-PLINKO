import 'package:flutter/material.dart';

import '../asset_library.dart';
import '../pipeline/metric.dart';
import 'disc_pill_btn.dart';

// ============================================================
// NoLinkStage — "No internet connection" screen.
// ============================================================
// Uses the orientation-aware Nowifi artwork. Retry rebuilds whatever
// screen the caller supplies (usually the BootRouter, which then re-
// runs the full connectivity → attribution → gate pipeline).
//
// SAFE-AREA NOTE (per project brief):
// The horizontal artwork is designed with content perfectly centred
// on the raw canvas. Wrapping the button in `SafeArea` on landscape
// devices with a punch-hole camera shifts the horizontal centre and
// the Retry button visibly slides off the artwork's central axis.
// So: horizontal orientation ⇒ NO SafeArea, `left/right = 0`,
// `Center(...)`. Portrait ⇒ SafeArea is fine (notch is top).
// ============================================================

class NoLinkStage extends StatefulWidget {
  const NoLinkStage({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<NoLinkStage> createState() => _NoLinkStageState();
}

class _NoLinkStageState extends State<NoLinkStage> {
  bool _reconnecting = false;

  @override
  void initState() {
    super.initState();
    Metric.screen('offline');
  }

  Future<void> _retry() async {
    if (_reconnecting) return;
    Metric.event('offline_retry');
    setState(() => _reconnecting = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final Size size = mq.size;
    final String bg =
        landscape ? AssetLibrary.horizontalNoLink : AssetLibrary.verticalNoLink;

    // Sizing follows gray_part_pitfalls.md §18 — width capped so the
    // pill never fills the full landscape width and never covers the
    // artwork's illustration.
    final double btnWidth = landscape
        ? (size.width * 0.28).clamp(220, 360).toDouble()
        : (size.width * 0.66).clamp(220, 360).toDouble();

    final Widget retry = _reconnecting
        ? const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF9E1B)),
            ),
          )
        : DiscPillBtn(
            label: 'RETRY',
            width: btnWidth,
            onTap: _retry,
          );

    // Portrait: button sits below the pin grid, ~10 % from bottom.
    // Landscape: button sits below the info card, in the middle
    // vertical zone, horizontally centred without SafeArea so the
    // notch cutout does not shift it off the artwork's centre line.
    final Widget positioned = landscape
        ? Positioned(
            left: 0,
            right: 0,
            top: size.height * 0.66,
            child: Center(child: retry),
          )
        : Positioned(
            left: 0,
            right: 0,
            bottom: size.height * 0.09,
            child: Center(child: retry),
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
          positioned,
        ],
      ),
    );
  }
}
