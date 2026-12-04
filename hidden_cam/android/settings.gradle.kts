pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    // Clear Windows ReadOnly attributes on SDK included-build & project build dirs before :gradle tasks run
    listOf(
        java.io.File("$flutterSdkPath/packages/flutter_tools/gradle/build"),
        file("../build"),
    ).forEach { root ->
        if (root.exists()) {
            root.walkTopDown().forEach { entry ->
                try {
                    java.nio.file.Files.setAttribute(entry.toPath(), "dos:readonly", false)
                } catch (_: Exception) {
                }
            }
        }
    }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.0.1" apply false
    id("org.jetbrains.kotlin.android") version "2.3.20" apply false
}

include(":app")
