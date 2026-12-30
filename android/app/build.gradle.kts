import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    kotlin("android")
    kotlin("plugin.serialization")
}

// The courses and the recorded runs belong to both games and stay in ios/.
val shared = rootDir.resolve("../ios")
val assets = layout.buildDirectory.dir("shared-assets").get().asFile

val copyCourses by tasks.registering(Sync::class) {
    from(shared.resolve("Data/Courses"))
    into(assets.resolve("courses"))
}
tasks.named("preBuild") { dependsOn(copyCourses) }

android {
    namespace = "com.idanmoshe.jerusalemcat"
    compileSdk = 36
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
    sourceSets["main"].assets.srcDir(assets)
    testOptions.unitTests.all {
        it.systemProperty("shared", shared.path)
        it.testLogging { showStandardStreams = true; events("passed", "failed") }
    }
}

kotlin { compilerOptions { jvmTarget = JvmTarget.JVM_17 } }

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    implementation("com.google.android.filament:filament-android:1.82.0")
    implementation("com.google.android.filament:filamat-android:1.82.0")
    testImplementation("junit:junit:4.13.2")
}
