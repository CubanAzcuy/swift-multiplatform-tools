plugins { id("com.android.application") }

android {
    namespace = "__ID__"
    compileSdk = 37
    sourceSets { getByName("main") { assets.srcDir("../../../assets") } }        // shared with the other platforms
    defaultConfig {
        applicationId = "__ID__"
        minSdk = 28
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }
    buildTypes {
        getByName("release") {
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.getByName("debug")       // use your own key to publish
        }
    }
}
// The app depends on the Kotlin of its Swift packages: see settings.gradle.kts
apply(from = rootProject.file("../../.build/android-modules-app.gradle.kts"))
