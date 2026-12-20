import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    fun loadKeystoreProperties(fileName: String): Pair<Properties, Boolean> {
        val properties = Properties()
        val propertiesFile = rootProject.file(fileName)
        if (propertiesFile.exists()) {
            properties.load(FileInputStream(propertiesFile))
        }

        val hasRequiredProperties = propertiesFile.exists() &&
            properties["keyAlias"] != null &&
            properties["keyPassword"] != null &&
            properties["storeFile"] != null &&
            properties["storePassword"] != null
        return properties to hasRequiredProperties
    }

    val (globalKeystoreProperties, hasGlobalKeystore) =
        loadKeystoreProperties("key-global.properties")
    val (earlyKeystoreProperties, hasEarlyKeystore) =
        loadKeystoreProperties("key-early.properties")

    namespace = "com.memexlab.memex"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "app.segundamente"
        multiDexEnabled = true
        minSdk = 26  // Required by health plugin 13.2.1
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        ndk {
            abiFilters.clear()
            abiFilters += "arm64-v8a"
        }
    }

    packaging {
        jniLibs {
            pickFirsts += "**/libonnxruntime.so"
        }
    }

    signingConfigs {
        if (hasGlobalKeystore) {
            create("globalRelease") {
                keyAlias = globalKeystoreProperties["keyAlias"] as String
                keyPassword = globalKeystoreProperties["keyPassword"] as String
                storeFile = file(globalKeystoreProperties["storeFile"] as String)
                storePassword = globalKeystoreProperties["storePassword"] as String
            }
        }
        if (hasEarlyKeystore) {
            create("earlyRelease") {
                keyAlias = earlyKeystoreProperties["keyAlias"] as String
                keyPassword = earlyKeystoreProperties["keyPassword"] as String
                storeFile = file(earlyKeystoreProperties["storeFile"] as String)
                storePassword = earlyKeystoreProperties["storePassword"] as String
            }
        }
    }

    val globalApplicationId = "app.segundamente"
    val globalEarlyApplicationId = "app.segundamente.early"
    val globalDevApplicationId = "app.segundamente.dev"

    // Static shortcut targetPackage must be a literal in each flavor overlay.
    // Android persists @string references as resource IDs in ShortcutInfo intents.
    flavorDimensions += "market"
    productFlavors {
        create("global") {
            dimension = "market"
            applicationId = globalApplicationId
            manifestPlaceholders["appLabel"] = "Segunda Mente"
            if (hasGlobalKeystore) {
                signingConfig = signingConfigs.getByName("globalRelease")
            }
        }
        create("globalEarly") {
            dimension = "market"
            applicationId = globalEarlyApplicationId
            manifestPlaceholders["appLabel"] = "Segunda Mente Early"
            if (hasEarlyKeystore) {
                signingConfig = signingConfigs.getByName("earlyRelease")
            }
        }
        create("globalDev") {
            dimension = "market"
            applicationId = globalDevApplicationId
            manifestPlaceholders["appLabel"] = "Segunda Mente Dev"
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("debug")
        }
        release {
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    applicationVariants.all {
        val variant = this
        outputs.all {
            val output = this as com.android.build.gradle.internal.api.BaseVariantOutputImpl
            output.outputFileName = "segundamente_${variant.flavorName}_${variant.versionName}_${variant.versionCode}.apk"
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.browser:browser:1.9.0")
    implementation("androidx.work:work-runtime:2.10.2")
    implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
}

// O sherpa_onnx traz libonnxruntime.so 1.24.3 (símbolos versionados); o plugin pede 1.28.0 e não carrega com ela.
configurations.all {
    resolutionStrategy.force("com.microsoft.onnxruntime:onnxruntime-android:1.24.3")
}
