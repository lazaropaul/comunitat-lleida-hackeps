plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "cat.lleida.lleida_civic"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "cat.lleida.lleida_civic"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // auth0_flutter needs Android 8.0 (API 26) or newer.
        minSdk = maxOf(flutter.minSdkVersion, 26)
        targetSdk = flutter.targetSdkVersion
        // Auth0 login callback: <auth0Scheme>://<auth0Domain>/android/<applicationId>/callback.
        // Set with -Pauth0Domain=… / -Pauth0Scheme=… or the AUTH0_DOMAIN / AUTH0_SCHEME
        // environment variables. The defaults only keep the build working without Auth0.
        manifestPlaceholders += mapOf(
            "auth0Domain" to ((project.findProperty("auth0Domain") as String?)
                ?: System.getenv("AUTH0_DOMAIN")?.takeIf { it.isNotBlank() }
                ?: "auth0.invalid"),
            "auth0Scheme" to ((project.findProperty("auth0Scheme") as String?)
                ?: System.getenv("AUTH0_SCHEME")?.takeIf { it.isNotBlank() }
                ?: "lleidacivic"),
        )
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
