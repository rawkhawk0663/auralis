import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.auralis.auralis"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.auralis.auralis"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Fester Signier-Schlüssel aus den GitHub-Geheimnissen (AURALIS_KEYSTORE als
    // Base64, AURALIS_KEYSTORE_PASSWORD). Nur mit immer demselben Schlüssel lässt
    // Android ein Update über die installierte App installieren. Fehlt er, wird
    // mit dem Test-Schlüssel signiert (nur für Versuche, nicht zum Weitergeben).
    val keystoreB64 = System.getenv("AURALIS_KEYSTORE") ?: ""
    val keystorePassword = System.getenv("AURALIS_KEYSTORE_PASSWORD") ?: ""
    val hasKey = keystoreB64.isNotBlank() && keystorePassword.isNotBlank()
    signingConfigs {
        if (hasKey) {
            create("release") {
                val f = layout.buildDirectory.file("auralis-release.jks").get().asFile
                f.parentFile.mkdirs()
                f.writeBytes(Base64.getMimeDecoder().decode(keystoreB64.trim()))
                storeFile = f
                storePassword = keystorePassword
                keyAlias = "auralis"
                keyPassword = keystorePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasKey) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            // Verkleinern und Namen verschleiern: erschwert das Auseinandernehmen der App.
            isMinifyEnabled = true
            isShrinkResources = true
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

dependencies {
    // Google-Anmeldung über die Play-Dienste (MainActivity.kt).
    implementation("com.google.android.gms:play-services-auth:22.0.0")
}
