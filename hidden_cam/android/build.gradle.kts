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
    val intermediatesDir = project.layout.buildDirectory.dir("intermediates/assets")
    tasks.configureEach {
        if (name.startsWith("cleanMerge") || name.endsWith("Assets")) {
            val assetsDirProvider = intermediatesDir
            doFirst {
                val assetsDir = assetsDirProvider.get().asFile
                if (assetsDir.exists()) {
                    assetsDir.walkTopDown().forEach { entry ->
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
