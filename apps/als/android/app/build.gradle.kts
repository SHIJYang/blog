import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

/**
 * 正式签名信息，三级兜底：
 *   1. android/key.properties（本地开发，已在 .gitignore 里）
 *   2. 环境变量 ALS_KEYSTORE_FILE / ALS_KEYSTORE_PASSWORD / ALS_KEY_ALIAS / ALS_KEY_PASSWORD
 *      （CI 或不想落盘密码时用这个）
 *   3. 都没有 → 退回 debug 签名，并打印警告（只适合本机调试，不能用于分发）
 *
 * 2026-12-03：此前 release 一直用 debug 签名，装出来是「未签名/调试签名的应用」，
 * 既不能覆盖升级其它机器打的包，也会被部分系统标记为不安全。
 */
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        FileInputStream(file).use { load(it) }
    }
}

fun signingValue(propertyKey: String, envKey: String): String? =
    keystoreProperties.getProperty(propertyKey) ?: System.getenv(envKey)

val releaseStoreFile = signingValue("storeFile", "ALS_KEYSTORE_FILE")
val releaseStorePassword = signingValue("storePassword", "ALS_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "ALS_KEY_ALIAS") ?: "niansheng"
val releaseKeyPassword = signingValue("keyPassword", "ALS_KEY_PASSWORD")
val hasReleaseSigning =
    releaseStoreFile != null && releaseStorePassword != null && releaseKeyPassword != null

if (!hasReleaseSigning) {
    logger.warn(
        "[signing] 未找到 key.properties 或 ALS_KEYSTORE_* 环境变量，release 包将使用 debug 签名，" +
            "不可用于分发。"
    )
}

android {
    namespace = "art.qisont.niansheng"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "art.qisont.niansheng"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://flutter.dev/to/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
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
