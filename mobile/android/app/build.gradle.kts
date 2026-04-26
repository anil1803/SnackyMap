plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

import java.util.Properties

android {
    namespace = "com.snackymap.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    flavorDimensions += "app"

    productFlavors {
        create("consumer") {
            dimension = "app"
            applicationId = "com.snackymap.app"
            manifestPlaceholders["appLabel"] = "SnackyMap"
            manifestPlaceholders["appIcon"] = "@mipmap/ic_launcher"
        }

        create("admin") {
            dimension = "app"
            applicationId = "com.snackymap.admin"
            manifestPlaceholders["appLabel"] = "SnackyMap Admin"
            manifestPlaceholders["appIcon"] = "@mipmap/ic_launcher"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.snackymap.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        val localProps = Properties().apply {
            val f = rootProject.file("local.properties")
            if (f.exists()) {
                f.inputStream().use { load(it) }
            }
        }

        val mapsKey =
            (project.findProperty("GOOGLE_MAPS_API_KEY") as String?)
                ?: (project.findProperty("google.maps.apiKey") as String?)
                ?: localProps.getProperty("GOOGLE_MAPS_API_KEY")
                ?: localProps.getProperty("google.maps.apiKey")
                ?: ""
        manifestPlaceholders["googleMapsApiKey"] = mapsKey
        manifestPlaceholders.putIfAbsent("appLabel", "SnackyMap")
        manifestPlaceholders.putIfAbsent("appIcon", "@mipmap/ic_launcher")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
