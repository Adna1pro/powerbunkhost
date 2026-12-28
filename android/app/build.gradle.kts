import groovy.json.JsonSlurper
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
    // Import the Firebase BoM
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))


    // TODO: Add the dependencies for Firebase products you want to use
    // When using the BoM, don't specify versions in Firebase dependencies
    implementation("com.google.firebase:firebase-analytics")


    // Street View (StreetViewPlatformView.kt). Keep the same version as
    // google_maps_flutter_android, which already brings this library in.
    implementation("com.google.android.gms:play-services-maps:20.0.0")

    // Add the dependencies for any other desired Firebase products
    // https://firebase.google.com/docs/android/setup#available-libraries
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
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
