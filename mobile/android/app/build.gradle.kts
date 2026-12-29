import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The key that signs releases: android/key.properties here (never commit it), or the
// ANDROID_* environment variables on the build server. Both name the same permanent key.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
fun signingValue(property: String, variable: String): String? =
    (keyProperties.getProperty(property) ?: System.getenv(variable))?.takeIf { it.isNotBlank() }
val releaseStore = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")

android {
    namespace = "com.ironlog.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.ironlog.app"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (releaseStore != null) {
            create("release") {
                storeFile = rootProject.file(releaseStore)
                storePassword = signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Without the key this is only a local test build: it cannot update an installed release,
            // and the release workflow refuses to publish it.
            signingConfig = signingConfigs.getByName(if (releaseStore == null) "debug" else "release")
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

// `flutter test` writes the test-only plugin integration_test into the generated plugin list.
// `flutter build --no-pub` does not write that list again, so a release build would fail.
val removeTestPlugins by tasks.registering {
    val registrant = file("src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java")
    doLast {
        if (!registrant.exists()) return@doLast
        val source = registrant.readText()
        val entry = Regex(
            """[ \t]*try \{\s*flutterEngine\.getPlugins\(\)\.add\(new dev\.flutter\.plugins\.integration_test\.[^}]*\} catch \(Exception e\) \{[^}]*\}\r?\n""",
        )
        val cleaned = source.replace(entry, "")
        if (cleaned != source) registrant.writeText(cleaned)
    }
}

tasks.matching { it.name == "compileReleaseKotlin" || it.name == "compileReleaseJavaWithJavac" }.configureEach {
    dependsOn(removeTestPlugins)
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.google.android.filament:filament-android:1.81.0")
    implementation("com.google.android.filament:gltfio-android:1.81.0")
    implementation("com.google.android.filament:filament-utils-android:1.81.0")
}
