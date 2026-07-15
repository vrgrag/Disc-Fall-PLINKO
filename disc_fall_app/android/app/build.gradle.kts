import java.util.Properties
import java.io.FileInputStream

// ============================================================
// Android app module — Disc Fall.
// ============================================================
// Identity mirrors:
//   • lib/setup/disc_core.dart → packageTag / storeTag / screenName
//   • android/app/src/main/kotlin/com/discfall/discfallgame/…
//   • android/app/google-services.json (when it lands) → package_name
// ============================================================

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Apply Google Services only once google-services.json is present.
// Lets the shell build BEFORE Firebase credentials arrive (the gate
// call short-circuits and the app routes to the native game).
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Release signing config from android/key.properties.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystore = keystorePropertiesFile.exists()
if (hasKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.discfall.discfallgame"

    // Per TZ §6 — targetSdk = 35, minSdk = 26, compileSdk = 36 for
    // plugin compatibility (see .cursor/rules/gray_part_pitfalls.md §2).
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        // flutter_local_notifications 22.x needs core-library
        // desugaring for java.time.* on API 26 (.cursor/rules/
        // gray_part_pitfalls.md §5).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.discfall.discfallgame"
        // Android 8.0 — lowest floor the current Firebase +
        // AppsFlyer + flutter_local_notifications stack supports.
        minSdk = 26
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasKeystore) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = if (hasKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
