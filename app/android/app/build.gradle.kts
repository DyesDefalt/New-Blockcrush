import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = file("../key.properties")
val keystoreProperties = Properties()
val resolvedKeystoreFile =
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
        val storeFilePath = keystoreProperties.getProperty("storeFile")?.trim().orEmpty()
        if (storeFilePath.isNotEmpty()) {
            val candidate = file(storeFilePath)
            if (candidate.exists()) candidate else rootProject.file(storeFilePath)
        } else {
            null
        }
    } else {
        null
    }

val hasReleaseKeystore =
    resolvedKeystoreFile != null &&
        resolvedKeystoreFile.exists() &&
        !keystoreProperties.getProperty("storePassword").isNullOrBlank() &&
        !keystoreProperties.getProperty("keyAlias").isNullOrBlank() &&
        !keystoreProperties.getProperty("keyPassword").isNullOrBlank()

val resolvedAdmobAppId =
    (project.findProperty("ADMOB_APP_ID") as String?)
        ?.trim()
        ?.takeIf { it.isNotEmpty() }
        ?: System.getenv("ADMOB_APP_ID")?.trim()?.takeIf { it.isNotEmpty() }
        ?: "ca-app-pub-3940256099942544~3347511713"

val requireReleaseConfig =
    (project.findProperty("requireReleaseConfig") as String?)
        ?.trim()
        ?.equals("true", ignoreCase = true) == true

val isTestAdmobAppId = resolvedAdmobAppId.startsWith("ca-app-pub-3940256099942544")

if (requireReleaseConfig) {
    if (!hasReleaseKeystore) {
        throw org.gradle.api.GradleException(
            "Release keystore configuration (android/key.properties + valid keystore file) is required when -PrequireReleaseConfig=true is set."
        )
    }
    if (isTestAdmobAppId) {
        throw org.gradle.api.GradleException(
            "Production ADMOB_APP_ID is required when -PrequireReleaseConfig=true is set (Google test App ID detected: $resolvedAdmobAppId)."
        )
    }
}

android {
    namespace = "com.kubosnap.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.kubosnap.app"
        minSdk = 26
        targetSdk = 35
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
        manifestPlaceholders["admobAppId"] = resolvedAdmobAppId
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = resolvedKeystoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            signingConfig =
                if (hasReleaseKeystore) {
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

flutter {
    source = "../.."
}

if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
