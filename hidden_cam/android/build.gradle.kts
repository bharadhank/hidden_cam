allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    val buildDirProvider = project.layout.buildDirectory
    tasks.configureEach {
        if (name.startsWith("clean") ||
            name.contains("Merge") ||
            name.startsWith("merge") ||
            name.startsWith("strip") ||
            name.startsWith("package") ||
            name.endsWith("Assets") ||
            name.endsWith("NativeLibs")
        ) {
            val subBuildDir = buildDirProvider
            doFirst {
                val rootOut = subBuildDir.get().asFile
                listOf(
                    java.io.File(rootOut, "intermediates"),
                    java.io.File(rootOut, "outputs"),
                ).forEach { dir ->
                    if (dir.exists()) {
                        dir.walkTopDown().forEach { entry ->
                            try {
                                java.nio.file.Files.setAttribute(
                                    entry.toPath(),
                                    "dos:readonly",
                                    false,
                                )
                            } catch (_: Exception) {
                            }
                        }
                    }
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
