import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'pref_box.dart';
import 'spoof_client.dart';

// ============================================================
// AlertsPipe — Firebase Messaging + local notification display.
// ============================================================
// Cold-start taps (app was killed): save the deep-link URL so the
// shell opens it on next boot via `PrefBox.takePendingUrl()`.
// Warm taps (app was backgrounded / foregrounded): deliver the URL
// live via [onDeepLink] without persisting it — push URLs are
// one-time (see .cursor/rules/android_gray_guide.md).
//
// Android notification channel id MUST match the AndroidManifest
// `default_notification_channel_id` meta-data. Small icon references
// `@drawable/ic_alert_flame` — a monochrome flame vector distinct
// from the launcher icon (fingerprint safety).
// ============================================================

// [FINGERPRINT] Rename BOTH per project. `kAlertChannelId` must
// EXACTLY equal the value of
// `com.google.firebase.messaging.default_notification_channel_id`
// meta-data in AndroidManifest.xml.
const String kAlertChannelId = 'df_bulletin_v1';
const String kAlertChannelName = 'Game Alerts';
const String _smallIcon = '@drawable/ic_alert_flame';

@pragma('vm:entry-point')
Future<void> _passiveBgHandler(RemoteMessage message) async {
  // The OS renders background notifications; the tap is processed on
  // resume (warm) or boot (cold). Nothing to do in this isolate.
}

class AlertsPipe {
  AlertsPipe(this._box);

  final PrefBox _box;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _ready = false;

  /// Warm push delivery — invoked with the URL the user tapped while
  /// the app was already running.
  void Function(String link)? onDeepLink;

  /// Fired when FCM rotates the token — the router MUST re-POST the
  /// gate body with the fresh token.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> bootUp() async {
    if (_ready) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_passiveBgHandler);

      await _wireLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_handleForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleWarmTap);

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) _handleColdTap(initial);

      _ready = true;
    } catch (_) {
      // Firebase not configured yet — push stays dormant, app continues.
    }
  }

  Future<void> _wireLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onDeepLink?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? plugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kAlertChannelId,
          kAlertChannelName,
          description: 'Bonuses, promos and updates',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests the Android 13+ notification permission. Records an
  /// OS-denied flag so the invite screen stops reappearing (Android
  /// silently ignores subsequent `requestPermission()` calls after a
  /// deny).
  Future<bool> askAlertPermission() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _box.markAlertsGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _box.markAlertsOsDenied();
    }
    return granted;
  }

  Future<void> _handleForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kAlertChannelId,
          kAlertChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kAlertChannelId,
      kAlertChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _handleColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _box.stashPendingUrl(link);
    }
  }

  void _handleWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onDeepLink?.call(link);
    }
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final dynamic res = await discNet
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
