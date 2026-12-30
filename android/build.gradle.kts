buildscript {
    dependencies { classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:2.4.0") } // Filament 1.82 is made with Kotlin 2.4
}

plugins {
    id("com.android.application") version "9.2.1" apply false
    kotlin("plugin.serialization") version "2.4.0" apply false
}
