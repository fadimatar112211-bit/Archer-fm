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

// stage_3d generates Filament material assets that the Android release lint
// model reads. Declare the task dependency explicitly for Gradle 9+.
subprojects {
    if (name == "stage_3d") {
        tasks.matching { it.name == "generateReleaseLintModel" }.configureEach {
            dependsOn("compileFilamentMaterials")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
