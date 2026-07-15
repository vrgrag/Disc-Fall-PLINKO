import 'package:flutter/material.dart';

import '../pipeline/alerts_pipe.dart';
import '../pipeline/gate_courier.dart';
import '../pipeline/net_probe.dart';
import '../pipeline/pref_box.dart';
import '../pipeline/track_hub.dart';
import '../setup/disc_core.dart';
import 'boot_router.dart';

/// Root MaterialApp. Owns the long-lived pipeline components and
/// hands them down to the router. Title is sourced from
/// `DiscCore.screenName` so it stays in sync with the manifest label
/// and store listing on every rename.
class RootApp extends StatelessWidget {
  const RootApp({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: DiscCore.screenName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF7A00),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF180B33),
        fontFamily: 'Roboto',
      ),
      home: BootRouter(
        box: box,
        netProbe: netProbe,
        tracker: tracker,
        gate: gate,
        alerts: alerts,
      ),
    );
  }
}
