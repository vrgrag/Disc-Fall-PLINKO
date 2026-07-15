import 'package:clarity_flutter/clarity_flutter.dart';

import '../setup/insight_env.dart';

// ============================================================
// Metric — crash-safe facade over Microsoft Clarity.
// ============================================================
// Clarity records the NATIVE Flutter surface (loading screen, permit
// prompt, native game, WebView container). The DOM INSIDE the
// WebView is invisible to replay — the offer-site funnel (register,
// login, deposit) is only visible if we emit custom events from the
// injected JS probe wired in `PortalScreen`.
//
// Every call is guarded so a Clarity failure can never bubble into
// the gray flow. Do not call `Clarity.*` directly — always route
// through `Metric` (contract in .cursor/rules/clarity_analytics.mdc).
// ============================================================

class Metric {
  const Metric._();

  /// If the project id is empty the shell degrades gracefully: the
  /// widget still wraps the root but no data is transmitted.
  static bool get isWired => kClarityProjectId.isNotEmpty;

  static ClarityConfig get config => ClarityConfig(
        projectId: kClarityProjectId,
        // Keep verbose while wiring a new project so `dart run` prints
        // HTTP 204 heartbeats; flip to None for release once verified.
        logLevel: LogLevel.None,
      );

  /// Group the session by AppsFlyer id + attach attribution tags.
  /// No-op on empty id so a missing af_id never wipes a good user id.
  static void identify(String? aid, {Map<String, String> tags = const {}}) {
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  /// Native screen: sets the label AND emits a stable per-screen event.
  static void screen(String name) {
    screenName(name);
    event('screen_$name');
  }

  /// Persistent `last_screen` tag so the dashboard can filter by it.
  static void screenName(String name) => _guard(() {
        Clarity.setCurrentScreenName(_clip(name, 255));
        Clarity.setCustomTag('last_screen', _clip(name, 255));
      });

  static void event(String name) =>
      _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));

  static void tag(String key, String value) {
    if (value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
