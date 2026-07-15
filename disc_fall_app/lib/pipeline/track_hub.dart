import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../setup/disc_core.dart';
import '../setup/secure_strings.dart';
import 'spoof_client.dart';

// ============================================================
// TrackHub — AppsFlyer install attribution + deep links.
// ============================================================
// Collects the install-conversion payload, deep-link click event and
// app-open attribution, then folds them into the gate request body.
//
// Organic false-positive guard: AppsFlyer sometimes reports
// `af_status: "Organic"` on the first conversion callback even for
// paid installs (documented SDK timing bug). When that happens we
// wait `DiscCore.organicRecheckDelay` seconds and query GCD to
// obtain the real attribution.
//
// Without a dev key the hub short-circuits: install-data future
// completes immediately with an empty map so the shell does not
// stall for 30 s before dropping into the native game.
// ============================================================

class TrackHub {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installPayload;
  Map<String, dynamic>? _deepLinkPayload;
  Map<String, dynamic>? _openAppPayload;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _awake = false;

  Future<void> wakeSdk() async {
    if (_awake) return;
    _awake = true;

    final String devKey = DiscCore.afDevKey;
    if (devKey.isEmpty) {
      _flagInstall(<String, dynamic>{});
      _flagDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: DiscCore.iosNumericStoreId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _unwrap(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: DiscCore.organicRecheckDelay),
        );
        final Map<String, dynamic>? recheck = await _gcdRecheck();
        _installPayload = recheck ?? payload;
      } else {
        _installPayload = payload;
      }
      _flagInstall(_installPayload ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _openAppPayload = _unwrap(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkPayload = Map<String, dynamic>.from(click);
      }
      _flagDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _flagInstall(<String, dynamic>{});
      _flagDeepLink();
    }
  }

  /// Waits up to [seconds] for the install-conversion payload.
  Future<Map<String, dynamic>> awaitInstallData({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  /// Waits up to 5 s for the deep-link callback.
  Future<void> awaitDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> deviceUid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Builds the merged config-request body.
  ///
  /// Merge order (per .cursor/rules/android_gray_guide.md §"Config
  /// Request Contract" §2):
  ///   1. onInstallConversionData — writes all keys as-is
  ///   2. onAppOpenAttribution    — putIfAbsent
  ///   3. onDeepLinking           — putIfAbsent
  ///   4. Device-side fields      — overwrite
  Future<Map<String, dynamic>> assembleGateBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installPayload != null) body.addAll(_installPayload!);
    _openAppPayload
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _deepLinkPayload
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await deviceUid() ?? '';
    body['bundle_id'] = DiscCore.packageTag;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = DiscCore.storeTag;
    body['locale'] = locale;

    // Omit both keys entirely when push has not initialised — never
    // send "" or null (backend distinguishes "no FCM" from "empty
    // token" and mis-routes). See android_gray_guide.md §3, §5.
    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
      final String proj = DiscCore.fbProject;
      if (proj.isNotEmpty) body['firebase_project_id'] = proj;
    }

    if (kDebugMode) {
      debugPrint('[TrackHub] gate body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRecheck() async {
    try {
      final String? deviceId = await deviceUid();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? DiscCore.iosNumericStoreId
          : DiscCore.packageTag;
      final String url = buildGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await discNet.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${DiscCore.afDevKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _flagInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _flagDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _unwrap(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map((dynamic k, dynamic v) =>
          MapEntry<String, dynamic>(k.toString(), v));
    }
    return <String, dynamic>{};
  }
}
