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

// The real shape of course 1, Nahlaot, squeezed as it stands in ios/Data:
// 14.4 MB in the APK. Course 1 alone for now; the other places join it
// when they are drawn, and the APK grows by each one (plan, step 5).
val copyPlace by tasks.registering(Sync::class) {
    from(shared.resolve("Data/Places")) { include("1.mesh") }
    into(assets.resolve("places"))
}

// The cat's body, as it stands in ios/Data; never a second copy here.
val copyCat by tasks.registering(Sync::class) {
    from(shared.resolve("Data/cat.body"))
    into(assets)
}

// The materials are made here, by matc from the Filament release of exactly the
// same version as the library below, and go into the APK as assets. Where matc
// is: FILAMENT_MATC (a Gradle property or an environment variable), or
// tools/filament/bin/matc in android/, or on the PATH. If it is nowhere, the
// build takes it from that one pinned release into the build folder: the
// GitHub App that pushes here may not write workflow files, so the workflow
// cannot fetch it. The phone never makes a material itself.
val matcGiven = (providers.gradleProperty("FILAMENT_MATC").orNull ?: System.getenv("FILAMENT_MATC"))?.let { file(it) }
    ?: rootDir.resolve("tools/filament/bin/matc").takeIf { it.canExecute() }
    ?: System.getenv("PATH")?.split(File.pathSeparator)?.map { File(it, "matc") }?.firstOrNull { it.canExecute() }

fun matc(): File {
    matcGiven?.takeIf { it.canExecute() }?.let { return it }
    val os = System.getProperty("os.name").lowercase()
    val archive = when {
        "win" in os -> "filament-v1.82.0-windows.tgz"
        "mac" in os -> "filament-v1.82.0-mac.tgz"
        else -> "filament-v1.82.0-linux.tgz"
    }
    val into = layout.buildDirectory.dir("matc").get().asFile
    val exe = into.resolve(if ("win" in os) "filament/bin/matc.exe" else "filament/bin/matc")
    if (!exe.canExecute()) {
        into.mkdirs()
        val tgz = into.resolve(archive)
        val url = "https://github.com/google/filament/releases/download/v1.82.0/$archive"
        println("matc was not found; taking it from $url")
        java.net.URI(url).toURL().openStream().use { input -> tgz.outputStream().use { input.copyTo(it) } }
        val untar = ProcessBuilder("tar", "-xzf", tgz.path, "-C", into.path, "filament/bin/${exe.name}")
            .redirectErrorStream(true).start()
        val said = untar.inputStream.readBytes().decodeToString()
        check(untar.waitFor() == 0 && exe.isFile) { "matc could not be taken from $url: $said" }
        exe.setExecutable(true)
    }
    return exe
}

val compileMaterials = fileTree(rootDir.resolve("materials")) { include("*.mat") }.map { source ->
    val made = assets.resolve("materials/${source.nameWithoutExtension}.filamat")
    tasks.register("compile${source.nameWithoutExtension.replaceFirstChar { it.uppercase() }}Material") {
        inputs.file(source)
        inputs.dir(rootDir.resolve("materials")) // the .glsl a material includes
        outputs.file(made)
        outputs.upToDateWhen { false } // small, and a mistake must never hide behind an old file
        doLast {
            made.parentFile.mkdirs()
            // Mobile OpenGL only, as the app asks Filament for OpenGL alone.
            // A .mat with a mistake makes matc fail, and that fails the build.
            // Run in materials/ so a material's #include "finish.glsl" and its kin
            // are found beside it, whichever way matc looks for them.
            val run = ProcessBuilder(matc().path, "-p", "mobile", "-a", "opengl", "-o", made.path, source.path)
                .directory(rootDir.resolve("materials"))
                .redirectErrorStream(true).start()
            val said = run.inputStream.readBytes().decodeToString()
            if (said.isNotBlank()) println(said)
            check(run.waitFor() == 0 && made.isFile) { "matc failed on ${source.name}" }
        }
    }
}
tasks.named("preBuild") { dependsOn(copyCourses, copyPlace, copyCat, compileMaterials) }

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
