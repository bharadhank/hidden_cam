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

fun clearDosReadOnly(dir: java.io.File) {
    if (!dir.exists()) return
    dir.walkTopDown().forEach { entry ->
        try {
            java.nio.file.Files.setAttribute(entry.toPath(), "dos:readonly", false)
        } catch (_: Exception) {
        }
    }
}

gradle.taskGraph.whenReady {
    val rootBuild = newBuildDir.asFile
    clearDosReadOnly(java.io.File(rootBuild, "app/intermediates"))
    clearDosReadOnly(java.io.File(rootBuild, "app/outputs"))
}

subprojects {
    val buildDirProvider = project.layout.buildDirectory
    tasks.configureEach {
        if (name == "preBuild" ||
            name.startsWith("clean") ||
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
                clearDosReadOnly(java.io.File(rootOut, "intermediates"))
                clearDosReadOnly(java.io.File(rootOut, "outputs"))
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
