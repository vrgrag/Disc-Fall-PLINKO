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

// ────────────────────────────────────────────────────────────
// Force every Android library subproject to compile against the
// same compileSdk our app uses (36+). Some plugins ship with
// compileSdk = 34 but their transitive deps (e.g.
// flutter_plugin_android_lifecycle) demand 36.
//
// This block MUST run BEFORE the `evaluationDependsOn(":app")`
// block below — otherwise the target subprojects will already be
// evaluated and Gradle refuses to attach an afterEvaluate callback
// (.cursor/rules/gray_part_pitfalls.md §2 + §7).
// ────────────────────────────────────────────────────────────
subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
