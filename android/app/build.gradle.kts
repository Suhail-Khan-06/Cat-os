import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    // (Same plugin block as the Flutter 3.50 app template.)
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. android/key.properties is git-ignored; see
// android/key.properties.example and RELEASE_CHECKLIST.md.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.suhailkhan.catos"
    // Google Play requires targetSdk 36+ for new apps and updates (from 2026-08-31).
    compileSdk = 36

    compileOptions {
        // flutter_local_notifications needs core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // PERMANENT once uploaded to Google Play. Change it NOW if you want a
        // different package name (also update namespace above and the
        // MainActivity package/folder).
        applicationId = "com.suhailkhan.catos"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Without key.properties this falls back to the debug key so that
            // `flutter build apk --release` still works for local testing.
            // Building an App Bundle without key.properties is blocked below.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

// AGP 9 removed the android { kotlinOptions {} } block (Flutter 3.50 template).
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

gradle.taskGraph.whenReady {
    val buildingBundle = allTasks.any { it.name.contains("bundleRelease", ignoreCase = true) }
    if (buildingBundle && !keystorePropertiesFile.exists()) {
        throw GradleException(
            "android/key.properties not found. Create your upload keystore and " +
                "key.properties (see android/key.properties.example) before building " +
                "a release App Bundle for Google Play."
        )
    }
}
