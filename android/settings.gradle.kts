pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS
    repositories { google(); mavenCentral() }
}
rootProject.name = "JerusalemCat"
include(":app")

// The CI logs want a sign-in, but a workflow command printed here
// becomes an annotation on the run, which anyone can read. So a
// failed build says why, in the open, instead of only "exit code 1".
// Registered in settings, the first script Gradle reads, so even a
// configuration failure is named.
gradle.buildFinished {
    failure?.let { failed ->
        val said = generateSequence(failed) { it.cause }
            .mapNotNull { it.message }
            .distinct()
            .joinToString(" <- ")
            .replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
            .take(900)
        println("::error::BUILD FAILED: $said")
    }
}
