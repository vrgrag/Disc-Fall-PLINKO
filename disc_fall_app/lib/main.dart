import 'dart:async';

import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'boot/root_app.dart';
import 'pipeline/alerts_pipe.dart';
import 'pipeline/gate_courier.dart';
import 'pipeline/metric.dart';
import 'pipeline/net_probe.dart';
import 'pipeline/pref_box.dart';
import 'pipeline/spoof_client.dart';
import 'pipeline/track_hub.dart';

// ============================================================
// main.dart — Disc Fall bootstrap.
// ============================================================
// Wiring order (do NOT reshuffle without reading the guide):
//
//   1. `WidgetsFlutterBinding.ensureInitialized()` — required before
//      any plugin call.
//   2. Firebase.initializeApp() + FirebaseAppCheck.activate() —
//      wrapped in try/catch because google-services.json arrives
//      later. If it fails here, gray mode simply degrades to the
//      native game.
//   3. Orientation whitelist — all four are enabled so loading, no-
//      wifi, permit and portal rotate freely. The native game re-
//      locks to portrait inside `_openNative()`.
//   4. Status bar transparent + light icons — loading artwork is
//      full-bleed.
//   5. `discNet.prime()` — builds the device-authentic User-Agent
//      used by BOTH the HTTP client and the WebView.
//   6. `PrefBox.bootPrefs()` — warms SharedPreferences into memory
//      so `BootRouter.build()` can read the run lane synchronously.
//   7. Pipeline components are constructed but not booted here —
//      `AlertsPipe.bootUp()` and `TrackHub.wakeSdk()` run inside
//      `BootRouter._drive()` after the loading screen is up.
// ============================================================

Future<void> main() async {
  runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      if (kDebugMode) {
        debugPrint('FlutterError: ${details.exceptionAsString()}');
      }
    };

    // Firebase + AppCheck are optional until real credentials land;
    // failures here must not block startup.
    try {
      await Firebase.initializeApp();
      await FirebaseAppCheck.instance.activate(
        androidProvider:
            kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
      );
    } catch (_) {}

    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));

    await discNet.prime();

    final PrefBox box = PrefBox();
    await box.bootPrefs();

    final NetProbe netProbe = NetProbe();
    final TrackHub tracker = TrackHub();
    final GateCourier gate = GateCourier(box);
    final AlertsPipe alerts = AlertsPipe(box);

    final Widget rootWidget = RootApp(
      box: box,
      netProbe: netProbe,
      tracker: tracker,
      gate: gate,
      alerts: alerts,
    );

    // ClarityWidget wraps the root ONLY when the project id is
    // present. On a fresh scaffold (id == "") we skip the wrapper
    // rather than instantiate ClarityWidget with an empty id and
    // hit an internal assert.
    runApp(
      Metric.isWired
          ? ClarityWidget(clarityConfig: Metric.config, app: rootWidget)
          : rootWidget,
    );
  }, (Object error, StackTrace stack) {
    debugPrint('Uncaught zone error: $error\n$stack');
  });
}
