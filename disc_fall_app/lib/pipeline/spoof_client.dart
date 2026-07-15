import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../setup/secure_strings.dart';

// ============================================================
// SpoofClient — HTTP client with a device-authentic User-Agent.
// ============================================================
// Outgoing requests (gate POST, GCD retry, push image fetch) and the
// WebView share ONE User-Agent string that mimics Chrome running on
// the real device. A default Dart / Flutter UA would be a trivial
// fingerprint for store scanners.
//
// GAME THEME CATEGORY: crash-adjacent (physics disc-drop game).
// → No `appid` / `appname` suffix. See
//   .cursor/rules/gray_user_agent.mdc §2.
// ============================================================

class SpoofClient extends http.BaseClient {
  final http.Client _delegate = http.Client();
  String _ua = 'Mozilla/5.0';

  String get userAgent => _ua;

  /// Reads device info and assembles the User-Agent. Call once in
  /// `main()` BEFORE any pipeline component sends its first request.
  Future<void> prime() async {
    final String chrome = _pick(openChromeStamp(), '149.0.7823.117');
    final String wk = _pick(openWkStamp(), '537.36');

    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await plugin.androidInfo;
        final String tag = a.display.isNotEmpty ? a.display : a.id;
        _ua = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$tag) '
            'AppleWebKit/$wk (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$wk';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await plugin.iosInfo;
        final String os = i.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$wk (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$wk';
      }
    } catch (_) {
      // Sane fallback if the plugin misbehaves — still passes as
      // real Chrome on a real Android.
      _ua = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UP1A.231005.007) '
          'AppleWebKit/$wk (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$wk';
    }
  }

  static String _pick(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}

/// Shared client used across every network component.
final SpoofClient discNet = SpoofClient();
