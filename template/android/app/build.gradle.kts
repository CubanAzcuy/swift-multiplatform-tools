plugins { id("com.android.application") }

android {
    namespace = "__ID__"
    compileSdk = 37
    defaultConfig {
        applicationId = "__ID__"
        minSdk = 29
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
dependencies { implementation(project(":metalcompose")) }
