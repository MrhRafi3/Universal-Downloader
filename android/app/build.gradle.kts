import java.io.File
import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val isReleaseBuildRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}

if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
} else if (isReleaseBuildRequested) {
    throw GradleException(
        "Missing release signing configuration: expected android/key.properties. " +
            "Create android/key.properties with storePassword, keyPassword, keyAlias, and storeFile."
    )
}

android {
    namespace = "com.antigravity.downloader.downloader_app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.antigravity.downloader.downloader_app"
        minSdk = 24
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                val storeFilePath = keystoreProperties.getProperty("storeFile")?.trim().orEmpty()
                val storePasswordValue = keystoreProperties.getProperty("storePassword")?.trim().orEmpty()
                val keyAliasValue = keystoreProperties.getProperty("keyAlias")?.trim().orEmpty()
                val keyPasswordValue = keystoreProperties.getProperty("keyPassword")?.trim().orEmpty()

                if (isReleaseBuildRequested) {
                    val missingKeys = buildList {
                        if (storeFilePath.isEmpty()) add("storeFile")
                        if (storePasswordValue.isEmpty()) add("storePassword")
                        if (keyAliasValue.isEmpty()) add("keyAlias")
                        if (keyPasswordValue.isEmpty()) add("keyPassword")
                    }
                    if (missingKeys.isNotEmpty()) {
                        throw GradleException(
                            "Incomplete release signing configuration in android/key.properties: " +
                                "missing ${missingKeys.joinToString(", ")}."
                        )
                    }
                }

                if (storeFilePath.isNotEmpty()) {
                    val userHome = System.getProperty("user.home")
                    val resolvedStoreFile = when {
                        storeFilePath.startsWith("~/") -> File(userHome, storeFilePath.removePrefix("~/"))
                        storeFilePath.startsWith("\$HOME/") -> File(userHome, storeFilePath.removePrefix("\$HOME/"))
                        else -> file(storeFilePath)
                    }
                    if (isReleaseBuildRequested && !resolvedStoreFile.exists()) {
                        throw GradleException(
                            "Release keystore file not found at the path configured in android/key.properties."
                        )
                    }
                    storeFile = resolvedStoreFile
                }
                if (storePasswordValue.isNotEmpty()) storePassword = storePasswordValue
                if (keyAliasValue.isNotEmpty()) keyAlias = keyAliasValue
                if (keyPasswordValue.isNotEmpty()) keyPassword = keyPasswordValue
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }

    splits {
        abi {
            isEnable = true
            reset()
            include("arm64-v8a", "armeabi-v7a", "x86_64")
            isUniversalApk = true
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
