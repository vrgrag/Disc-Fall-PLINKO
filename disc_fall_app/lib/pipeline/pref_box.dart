import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core_types/run_lane.dart';

// ============================================================
// PrefBox — persistence layer (prefs + secure storage).
// ============================================================
// Plain flags live in SharedPreferences; URLs live in encrypted
// secure storage. Keys are intentionally terse and neutral — they
// must not reveal intent in a `dumpsys` prefs dump.
// ============================================================

class PrefBox {
  PrefBox({FlutterSecureStorage? secure})
      : _safe = secure ?? const FlutterSecureStorage();

  static const String _kLane = 'df_lane_v2';
  static const String _kCachedLink = 'df_link_data';
  static const String _kLinkExpires = 'df_link_expires';
  static const String _kPermitCooldown = 'df_permit_cooldown';
  static const String _kAlertsOk = 'df_alerts_ok';
  static const String _kAlertsOsDenied = 'df_alerts_denied_os';
  static const String _kPendingUrl = 'df_pending_url';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _safe;

  Future<void> bootPrefs() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Run lane (which experience this install belongs to) ──
  RunLane currentLane() => RunLane.parse(_prefs.getString(_kLane));

  Future<void> saveLane(RunLane lane) =>
      _prefs.setString(_kLane, lane.serialise());

  // ── Cached portal URL (secure) ──
  Future<String?> readPortalUrl() => _safe.read(key: _kCachedLink);

  Future<void> writePortalUrl(String link) =>
      _safe.write(key: _kCachedLink, value: link);

  // ── Portal URL expiry (unix seconds) ──
  int? readLinkExpires() => _prefs.getInt(_kLinkExpires);

  Future<void> writeLinkExpires(int unixSeconds) =>
      _prefs.setInt(_kLinkExpires, unixSeconds);

  bool linkExpired() {
    final int? cutoff = readLinkExpires();
    if (cutoff == null) return true;
    return _now() >= cutoff;
  }

  // ── Push permission state ──
  bool areAlertsGranted() => _prefs.getBool(_kAlertsOk) ?? false;

  Future<void> markAlertsGranted(bool value) =>
      _prefs.setBool(_kAlertsOk, value);

  /// True once the user denied the OS dialog — subsequent
  /// `requestPermission()` calls are silently ignored on Android.
  bool areAlertsOsDenied() => _prefs.getBool(_kAlertsOsDenied) ?? false;

  Future<void> markAlertsOsDenied() =>
      _prefs.setBool(_kAlertsOsDenied, true);

  int? readPermitCooldown() => _prefs.getInt(_kPermitCooldown);

  Future<void> writePermitCooldown(int unixSeconds) =>
      _prefs.setInt(_kPermitCooldown, unixSeconds);

  /// Decides whether to show the push-invite promo before the portal.
  bool shouldOfferPermit() {
    if (areAlertsGranted()) return false;
    if (areAlertsOsDenied()) return false;
    final int? until = readPermitCooldown();
    if (until == null) return true;
    return _now() >= until;
  }

  // ── One-time push URL (secure, consumed once) ──
  Future<void> stashPendingUrl(String? link) async {
    if (link == null) {
      await _safe.delete(key: _kPendingUrl);
    } else {
      await _safe.write(key: _kPendingUrl, value: link);
    }
  }

  Future<String?> takePendingUrl() async {
    final String? link = await _safe.read(key: _kPendingUrl);
    if (link != null) await _safe.delete(key: _kPendingUrl);
    return link;
  }

  static int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
