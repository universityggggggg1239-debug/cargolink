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
// ar_flutter_plugin_plus asks Gradle for exactly Java 17 (jvmToolchain(17)), which is not
// installed here. Let it compile with the JDK that runs Gradle; its bytecode target stays 17.
subprojects {
    if (name == "ar_flutter_plugin_plus") {
        afterEvaluate {
            extensions.findByType<JavaPluginExtension>()
                ?.toolchain
                ?.languageVersion
                ?.set(JavaLanguageVersion.current())
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
