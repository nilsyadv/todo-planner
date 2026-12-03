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

// Android Lint's javadoc parser crashes (NoSuchMethodError in
// JavaDocParser.parseDataItem) while checking the Java sources of some
// plugin modules (in_app_purchase_android, webview_flutter_android), which
// fails every release build. It is a lint tooling bug, not an app bug, and
// release lint of third-party plugin code is not actionable for us anyway.
// The app module keeps its own lintVital check.
subprojects {
    if (project.name != "app") {
        tasks.whenTaskAdded {
            if (name.startsWith("lintVital")) enabled = false
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
