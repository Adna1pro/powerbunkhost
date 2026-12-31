import groovy.json.JsonSlurper
import java.util.Base64
import java.util.Properties

// One key for everything: it is read from env.json (project root), so the
// native map and the REST calls always use the same MAPS_API_KEY.
// Fallback: MAPS_API_KEY=... in android/local.properties.
fun mapsApiKey(): String {
    val envFile = rootProject.file("../env.json")
    if (envFile.exists()) {
        val json = JsonSlurper().parseText(envFile.readText()) as Map<*, *>
        val key = json["MAPS_API_KEY"]?.toString()
        if (!key.isNullOrBlank()) return key
    }
    val props = Properties()
    val lp = rootProject.file("local.properties")
    if (lp.exists()) lp.inputStream().use { props.load(it) }
    return props.getProperty("MAPS_API_KEY") ?: ""
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

dependencies {
    // Street View (StreetViewPlatformView.kt). Keep the same version as
    // google_maps_flutter_android, which already brings this library in.
    implementation("com.google.android.gms:play-services-maps:20.0.0")
}

// Release signing: android/key.properties (never commit it or the .jks).
val keystoreFile = rootProject.file("key.properties")
val keystoreProps = Properties()
if (keystoreFile.exists()) keystoreFile.inputStream().use { keystoreProps.load(it) }

android {
    namespace = "com.powerbunk.host.powerbunkhost"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            if (keystoreFile.exists()) {
                keyAlias = keystoreProps.getProperty("keyAlias")
                keyPassword = keystoreProps.getProperty("keyPassword")
                storeFile = file(keystoreProps.getProperty("storeFile"))
                storePassword = keystoreProps.getProperty("storePassword")
            }
        }
    }

    defaultConfig {
        // Matches google-services.json. Keep it as is for sideloaded APKs;
        // changing it means downloading a new google-services.json.
        applicationId = "com.powerbunk.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey()
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Search and brand logos get their keys from env.json only when Flutter is told
// to read it. Without that option the app still builds, but search finds
// nothing and logos show initials. So stop with a clear message instead.
// Flutter passes the values as a comma-separated list of base64 "NAME=value".
fun hasDartDefine(name: String): Boolean =
    (project.findProperty("dart-defines")?.toString() ?: "")
        .split(",")
        .filter { it.isNotBlank() }
        .any { String(Base64.getDecoder().decode(it)).startsWith("$name=") }

gradle.taskGraph.whenReady {
    val buildsApp = allTasks.any {
        it.project == project && it.name.startsWith("compileFlutterBuild")
    }
    if (buildsApp && rootProject.file("../env.json").exists() &&
        mapsApiKey().isNotBlank() && !hasDartDefine("MAPS_API_KEY")
    ) {
        throw GradleException(
            "The app was started without its keys, so search and brand logos " +
                    "would not work. In Android Studio, pick \"Powerbunk\" next to " +
                    "the Run button. In Terminal, add " +
                    "--dart-define-from-file=env.json"
        )
    }
}

// A release APK signed with the wrong key would have the wrong SHA-1 and
// break the map, search and Google sign-in. So stop instead of guessing.
gradle.taskGraph.whenReady {
    val releaseBuild = allTasks.any {
        it.project == project && it.name.contains("Release", ignoreCase = true)
    }
    if (releaseBuild && !keystoreFile.exists()) {
        throw GradleException(
            "android/key.properties not found. Create it before building " +
                    "a release APK (see the build steps)."
        )
    }
    // The bundle is what goes to Google Play. Without real SMS codes anyone
    // could sign in with any number and the code 123456. REAL_OTP also makes
    // the app refuse a server that still uses its test code.
    val realOtp = (findProperty("dart-defines") as String? ?: "")
        .split(",")
        .any { String(Base64.getDecoder().decode(it)) == "REAL_OTP=true" }
    if (!realOtp && allTasks.any { it.project == project && it.name == "bundleRelease" }) {
        throw GradleException(
            "A Play Store bundle needs real SMS codes: add " +
                    "--dart-define=REAL_OTP=true (RELEASE.md, step 7)."
        )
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
