pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "__PRODUCT__"
include(":app")
// The Kotlin that comes with the Swift packages this app uses. `swift-multiplatform android build` writes the file.
val modules = file("../../.build/android-modules.gradle.kts")
require(modules.exists()) { "Run this once in the app's folder: swift-multiplatform android build" }
apply(from = modules)
