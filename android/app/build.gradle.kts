import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.monkeyVibe.kitchen_ai"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.monkeyVibe.kitchen_ai"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // --- BLOQUE DE SEGURIDAD PARA FIRMA (A PRUEBA DE FALLOS) ---
    val keystoreProperties = Properties()
    val keystorePropertiesFile = if (rootProject.file("key.properties").exists()) {
        rootProject.file("key.properties")
    } else if (file("key.properties").exists()) {
        file("key.properties")
    } else {
        null
    }

    if (keystorePropertiesFile != null) {
        keystoreProperties.load(FileInputStream(keystorePropertiesFile))
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storePassword = keystoreProperties.getProperty("storePassword")
            val storePath = keystoreProperties.getProperty("storeFile")
            if (storePath != null) {
                storeFile = if (file(storePath).exists()) {
                    file(storePath)
                } else if (rootProject.file(storePath).exists()) {
                    rootProject.file(storePath)
                } else if (file("upload-keystore.jks").exists()) {
                    file("upload-keystore.jks")
                } else {
                    null
                }
            }
        }
    }
    // -----------------------------------------------------------

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

flutter {
    source = "../.."
}