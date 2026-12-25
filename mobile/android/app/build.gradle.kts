import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The key that signs releases for a store. `key.properties` (never committed) names it:
// storeFile, storePassword, keyAlias, keyPassword.
val releaseKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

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
        if (!releaseKey.isEmpty) {
            create("release") {
                storeFile = rootProject.file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Without a release key the APK is signed with the debug key: fine on the own phone,
            // but a store refuses it.
            signingConfig = signingConfigs.getByName(if (releaseKey.isEmpty) "debug" else "release")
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
