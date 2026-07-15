# Disc Fall — release ProGuard rules.
# Keep Flutter embedding + plugin registrant intact.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.plugins.** { *; }

# AppsFlyer runtime reflection.
-keep class com.appsflyer.** { *; }
-keep class com.appsflyer.internal.** { *; }
-dontwarn com.appsflyer.**

# Firebase Messaging services.
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**

# Play Services / GMS.
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# Play Core (deferred components) — only used by Flutter's optional
# DynamicFeature module loader; not present in standard app builds.
-dontwarn com.google.android.play.core.**

# WebView JavaScript interface.
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
