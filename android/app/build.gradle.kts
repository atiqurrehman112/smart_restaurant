plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A single, isolated Linux build may omit signing. These are build guardrails,
// not proof of identity. The owner must check the run and APK before signing.
val unsignedRequest = providers.environmentVariable("SMART_RESTAURANT_CI_UNSIGNED").orNull
val unsignedCi = unsignedRequest == "arm64-10"
if (unsignedRequest != null) {
    val required = mapOf(
        "GITHUB_ACTIONS" to "true",
        "GITHUB_REPOSITORY" to "atiqurrehman112/smart_restaurant",
        "GITHUB_REPOSITORY_ID" to "1494229687",
        "GITHUB_ACTOR_ID" to "234456683",
        "GITHUB_REF" to "refs/heads/ci/phase12-arm64-10-r2",
        "GITHUB_EVENT_NAME" to "push",
        "RUNNER_ENVIRONMENT" to "github-hosted",
        "RUNNER_OS" to "Linux",
    )
    check(unsignedCi && System.getProperty("os.name") == "Linux" &&
        required.all { (key, value) -> System.getenv(key) == value } &&
        !providers.environmentVariable("SMART_RESTAURANT_SIGNING_PASSWORD").isPresent &&
        !providers.gradleProperty("android.injected.signing.store.file").isPresent
    ) { "Unsigned release refused outside the dedicated credential-free CI job." }
}

// The owner supplies a single PKCS12 password for one build process.
// Never load key.properties or use a developer's debug identity for release.
val releasePassword = providers.environmentVariable("SMART_RESTAURANT_SIGNING_PASSWORD")
    .orNull?.takeUnless { it.isBlank() }
val releaseStore = File(System.getProperty("user.home"), ".smart-restaurant/signing/release.p12")
val signingError = when {
    unsignedCi -> {
        val tasksRequested = gradle.startParameter.taskNames.map { it.substringAfterLast(':') }
        if (tasksRequested == listOf("assembleRelease") &&
            providers.gradleProperty("target-platform").orNull == "android-arm64" &&
            providers.gradleProperty("split-per-abi").orNull == "true" &&
            providers.gradleProperty("force-version-code-ignoring-abi").orNull == "true"
        ) null else "CI only permits the ARM64 release APK."
    }
    providers.gradleProperty("android.injected.signing.store.file").isPresent ->
        "Injected signing overrides are not supported."
    releasePassword == null -> "Missing owner signing password."
    !releaseStore.isFile || !releaseStore.canRead() -> "Missing or unreadable owner release.p12."
    releaseStore.toPath().toRealPath().startsWith(rootDir.parentFile.toPath().toRealPath()) ->
        "The signing key must be outside the repository."
    else -> null
}

val requireReleaseSigning = tasks.register("requireReleaseSigning") {
    val problem = signingError
    doLast {
        if (problem != null) {
            throw GradleException("Release signing blocked: $problem See docs/DEPLOYMENT_GUIDE.md.")
        }
    }
}

// Check the actual task graph, including aggregate builds and app bundles.
tasks.configureEach {
    if (name in setOf("preReleaseBuild", "validateSigningRelease", "packageRelease",
            "packageReleaseBundle", "signReleaseBundle")) {
        dependsOn(requireReleaseSigning)
    }
}

android {
    namespace = "com.smartrestaurant.smart_restaurant"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    if (unsignedCi) {
        buildToolsVersion = "36.0.0"
        check(compileSdk == 36 && flutter.targetSdkVersion == 36 && ndkVersion == "28.2.13676358")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.smartrestaurant.smart_restaurant"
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
            storeFile = releaseStore
            storeType = "PKCS12"
            keyAlias = "smart-restaurant-release"
            storePassword = releasePassword
            keyPassword = releasePassword
        }
    }

    buildTypes {
        release {
            signingConfig = if (unsignedCi) null else signingConfigs.getByName("release")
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

// Functions' optional legacy push-token provider tries to register with real
// Firebase even in emulator mode. Push messaging is outside this app's scope.
// Keep firebase-iid-interop, which Functions uses for its optional interface.
configurations.configureEach {
    exclude(group = "com.google.firebase", module = "firebase-iid")
}

dependencies {
    // 23.0.1 makes the unused IID provider optional; 23.0.0 requires it at startup.
    implementation("com.google.firebase:firebase-functions:23.0.1")
}
