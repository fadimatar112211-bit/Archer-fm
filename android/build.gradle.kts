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

// stage_3d generates Filament material assets consumed by Android release lint.
// Gradle 9 validates task output dependencies for both lint model generation
// and the final lint analysis task.
subprojects {
    if (name == "stage_3d") {
        tasks.matching {
            it.name == "generateReleaseLintModel" ||
                it.name == "generateReleaseLintVitalModel" ||
                it.name == "lintVitalAnalyzeRelease"
        }.configureEach {
            dependsOn("compileFilamentMaterials")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
