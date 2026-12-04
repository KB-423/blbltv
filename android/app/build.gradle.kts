plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val fixedSigningStoreFile = rootProject.file("keystore/bili_tv-release.jks")
val fixedSigningPasswordFile = rootProject.file("keystore/.password")

require(fixedSigningStoreFile.isFile) {
    "缺少固定签名文件: ${fixedSigningStoreFile.absolutePath}"
}
require(fixedSigningPasswordFile.isFile) {
    "缺少固定签名密码文件: ${fixedSigningPasswordFile.absolutePath}"
}

val fixedSigningPassword =
    fixedSigningPasswordFile.readText(Charsets.UTF_8).trim()
require(fixedSigningPassword.isNotEmpty()) {
    "固定签名密码文件为空: ${fixedSigningPasswordFile.absolutePath}"
}

android {
    namespace = "cloud.kitasaitamablues.bili_tv"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "cloud.kitasaitamablues.bili_tv"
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

    signingConfigs {
        create("release") {
            storeFile = fixedSigningStoreFile
            storePassword = fixedSigningPassword
            keyAlias = "bili_tv_release"
            keyPassword = fixedSigningPassword
            enableV1Signing = true
            enableV2Signing = true
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("release")
        }
        release {
            signingConfig = signingConfigs.getByName("release")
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
    val media3Version = "1.11.0"
    implementation("androidx.media3:media3-exoplayer:$media3Version")
    implementation("androidx.media3:media3-exoplayer-hls:$media3Version")
    implementation("androidx.media3:media3-exoplayer-dash:$media3Version")
    implementation("androidx.media3:media3-datasource:$media3Version")
}
