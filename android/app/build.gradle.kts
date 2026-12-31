plugins {
    id("com.android.application")
    kotlin("plugin.serialization")
}

// The courses and the recorded runs belong to both games and stay in ios/.
val shared = rootDir.resolve("../ios")
val assets = layout.buildDirectory.dir("shared-assets").get().asFile

val copyCourses by tasks.registering(Sync::class) {
    from(shared.resolve("Data/Courses"))
    into(assets.resolve("courses"))
}

// The materials are made here, by matc from the Filament release of exactly the
// same version as the library below, and go into the APK as assets. Where matc
// is: FILAMENT_MATC (a Gradle property or an environment variable), or
// tools/filament/bin/matc in android/, or on the PATH. Without it the build
// stops and says so: the phone never makes a material itself.
val matc = (providers.gradleProperty("FILAMENT_MATC").orNull ?: System.getenv("FILAMENT_MATC"))?.let { file(it) }
    ?: rootDir.resolve("tools/filament/bin/matc").takeIf { it.canExecute() }
    ?: System.getenv("PATH")?.split(File.pathSeparator)?.map { File(it, "matc") }?.firstOrNull { it.canExecute() }

val compileMaterials = fileTree(rootDir.resolve("materials")) { include("*.mat") }.map { source ->
    val made = assets.resolve("materials/${source.nameWithoutExtension}.filamat")
    tasks.register<Exec>("compile${source.nameWithoutExtension.replaceFirstChar { it.uppercase() }}Material") {
        inputs.file(source)
        matc?.let { inputs.file(it) }
        outputs.file(made)
        outputs.upToDateWhen { false } // small, and a mistake or a missing matc must never hide behind an old file
        doFirst {
            if (matc == null || !matc.canExecute()) throw GradleException(
                "matc was not found. Get it from the Filament v1.82.0 release " +
                    "(https://github.com/google/filament/releases/tag/v1.82.0), the archive for this " +
                    "computer, and set FILAMENT_MATC to filament/bin/matc inside it, or put matc at " +
                    "android/tools/filament/bin/matc, or on the PATH."
            )
            made.parentFile.mkdirs()
        }
        // Mobile OpenGL only, as the app asks Filament for OpenGL alone.
        // No ignoreExitValue: a .mat with a mistake fails the build.
        commandLine(matc?.path ?: "matc", "-p", "mobile", "-a", "opengl", "-o", made.path, source.path)
    }
}
tasks.named("preBuild") { dependsOn(copyCourses, compileMaterials) }

android {
    namespace = "com.idanmoshe.jerusalemcat"
    compileSdk = 37 // Filament 1.82 asks for it
    defaultConfig {
        applicationId = "com.idanmoshe.jerusalemcat"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "0.1"
        ndk { abiFilters += "arm64-v8a" }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    sourceSets["main"].assets.directories += assets.path
    testOptions.unitTests.all {
        it.systemProperty("shared", shared.path)
        it.testLogging { showStandardStreams = true; events("passed", "failed") }
    }
}

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    implementation("com.google.android.filament:filament-android:1.82.0")
    testImplementation("junit:junit:4.13.2")
}
