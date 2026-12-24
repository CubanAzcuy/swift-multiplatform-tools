pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "__PRODUCT__"
include(":app", ":swiftmultiplatform")
project(":swiftmultiplatform").projectDir = file("__LIBRARY__/Platforms/Android/host")
