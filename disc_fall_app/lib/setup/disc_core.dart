import 'legal_links.dart';
import 'secure_strings.dart';

// ============================================================
// DiscCore — single access point for app-wide constants.
// ============================================================
// Identity values are plain strings; endpoints/credentials resolve
// lazily through the keystream in `secure_strings.dart` so plaintext
// never lands in the compiled binary.
// ============================================================

class DiscCore {
  const DiscCore._();

  // ─────────────────────────────────────────────────────────
  // Identity — must match everywhere.
  // ─────────────────────────────────────────────────────────
  //
  //   • android/app/build.gradle.kts → applicationId + namespace
  //   • android/app/src/main/kotlin/**/MainActivity.kt package line
  //   • android/app/google-services.json (when it lands) → package_name
  //
  // packageTag == storeTag for Android-only projects. `screenName`
  // must match AndroidManifest `android:label`.
  static const String packageTag = 'com.discfall.discfallgame';
  static const String storeTag = 'com.discfall.discfallgame';
  static const String screenName = 'Disc Fall';

  // iOS App Store numeric id — unused on Android-only projects.
  static const String iosNumericStoreId = '';

  // ─────────────────────────────────────────────────────────
  // Resolved endpoints / credentials.
  // ─────────────────────────────────────────────────────────
  static String get gatewayEndpoint => openGatewayUrl();
  static String get afDevKey => openAfDevKey();
  static String get fbProject => openFbProject();

  // ─────────────────────────────────────────────────────────
  // Public legal URLs.
  // ─────────────────────────────────────────────────────────
  static const String siteRoot = discHome;
  static const String privacyUrl = discPrivacyUrl;
  static const String supportUrl = discSupportUrl;

  // ─────────────────────────────────────────────────────────
  // Timing knobs.
  // ─────────────────────────────────────────────────────────
  /// Skip-cooldown for the push-invite screen (3 days, per TZ).
  /// Do not lower without manager approval.
  static const int permitSnoozeSeconds = 3 * 24 * 60 * 60;

  /// Delay before re-checking AppsFlyer attribution via GCD when the
  /// SDK's first callback reports `af_status: "Organic"`.
  static const int organicRecheckDelay = 5;
}
