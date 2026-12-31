// In a Kotlin build script the name `java` is the Java extension, not
// the package, so java.net.URI and friends do not resolve; the classes
// the matc/astcenc downloaders and the picture packer use are imported
// by name instead. That one shadowing is what failed every CI run
// from the first matc download (run #6) to #22: the script never
// compiled, so no task ever ran.
import java.awt.image.BufferedImage
import java.net.URI
import java.security.MessageDigest
import java.util.zip.ZipInputStream
import javax.imageio.ImageIO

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

// The real shapes of the four places that are drawn, in the plan's order
// 1, then 7, 5, 2, squeezed as they stand in ios/Data and read from there
// only: no second copy is kept in android/. With their sheets and ground
// maps they weigh 127.5 MB together (1: 20.7, 7: 35.7, 5: 33.3, 2: 37.9 MB,
// measured Dec 31); the next places wait for the asset packs of plan step 5,
// or the APK passes the 150 MB aim by more than it already does with these
// four. A hand-installed APK carries its places inside, so the test build
// takes the list it carries as a property (plan step 5): -Pplaces=1,7 makes
// an APK with those two real places and the rest in boxes, about 69 MB
// lighter. The default is all four, as before.
val placesCarried: List<Int> = providers.gradleProperty("places").orNull
    ?.split(",")?.map { it.trim().toInt() } ?: listOf(1, 7, 5, 2)
require(placesCarried.isNotEmpty() && placesCarried.all { it in listOf(1, 7, 5, 2) }) {
    "-Pplaces takes a comma list of the real places 1, 7, 5, 2, not $placesCarried"
}
val copyPlace by tasks.registering(Sync::class) {
    inputs.property("placesCarried", placesCarried)
    from(shared.resolve("Data/Places")) {
        include(placesCarried.flatMap { listOf("$it.mesh", "$it.things") })
    }
    into(assets.resolve("places"))
}

// The others of plan 3.4, the same shapes on every course: the dove
// (birds.things, 1.8 MB), the pigeons (2.3 MB) and the people (6.6 MB),
// 10.7 MB together, measured Dec 31. -Pothers=false leaves them out of a
// test APK; the app then shows the real place with nobody else in it.
// Copy, not Sync: places/ is shared with copyPlace and copyCity.
val othersCarried = providers.gradleProperty("others").orNull != "false"
val copyOthers by tasks.registering(Copy::class) {
    inputs.property("othersCarried", othersCarried)
    from(shared.resolve("Data/Places")) {
        include("birds.things", "pigeons.things", "people.things")
    }
    into(assets.resolve("places"))
    // Left out means left out, also on a build folder that carried them
    // before: a skipped copy would leave the last build's files in the APK.
    doLast {
        if (!othersCarried) {
            for (name in listOf("birds.things", "pigeons.things", "people.things")) {
                assets.resolve("places/$name").delete()
            }
        }
    }
}

// The loading pictures (plan 4.3), as they stand in ios/Data/Loading:
// 4.5 MB in the APK, read scaled down on the phone so the first picture
// is there within a second.
val copyLoading by tasks.registering(Sync::class) {
    from(shared.resolve("Data/Loading"))
    into(assets.resolve("loading"))
}

// The city map (plan 4.4): where the pins stand, the small city itself
// (7.6 MB squeezed, about 0.6 million triangles, thinned on the low
// level), and its sheet. The credit that goes with them is in the words
// and is never taken out. Copy, not Sync: it writes into the assets root
// and into places/ and pictures/, which other tasks own parts of, and a
// Sync there would sweep their files away (the cat's body, the place,
// the pictures) depending on the order the tasks happen to run in.
val copyCity by tasks.registering(Copy::class) {
    from(shared.resolve("Data")) { include("City.json") }
    from(shared.resolve("Data/Places")) {
        include("city.mesh")
        into("places")
    }
    from(shared.resolve("Data/Places")) {
        include("city.jpg")
        into("pictures/Places")
    }
    into(assets)
}

// The sounds (plan 4.6), as they stand in ios/Sound; Feel opens them
// where they lie, so they are not compressed again in the APK.
val copySounds by tasks.registering(Sync::class) {
    from(shared.resolve("Sound")) { include("*.wav", "*.mp3") }
    into(assets.resolve("sound"))
}

// The words (plan 4.2): every text is written once, in the catalog, and
// the strings.xml kept here must be exactly what the tool makes from it
// and from android_only_texts.json, in both languages, or the build fails.
val checkWords by tasks.registering {
    val made = layout.buildDirectory.dir("words-check").get().asFile
    inputs.file(shared.resolve("JerusalemCat/Localizable.xcstrings"))
    inputs.file(rootDir.resolve("tools/android_only_texts.json"))
    inputs.file(rootDir.resolve("tools/words.py"))
    doLast {
        val run = ProcessBuilder(
            "python3", rootDir.resolve("tools/words.py").path, "--out", made.path,
        ).redirectErrorStream(true).start()
        val said = run.inputStream.readBytes().decodeToString()
        if (said.isNotBlank()) println(said)
        check(run.waitFor() == 0) { "words.py failed" }
        for (folder in listOf("values", "values-iw")) {
            val kept = rootDir.resolve("app/src/main/res/$folder/strings.xml")
            val fresh = made.resolve("$folder/strings.xml")
            check(kept.readText() == fresh.readText()) {
                "$kept has drifted from the catalog: run python3 android/tools/words.py --out android/app/src/main/res"
            }
        }
    }
}

// The cat's body, as it stands in ios/Data; never a second copy here.
// Copy, not Sync, for the same reason as copyCity: the assets root is
// shared, and a Sync would delete everything else that lives there.
val copyCat by tasks.registering(Copy::class) {
    from(shared.resolve("Data/cat.body"))
    into(assets)
}

// The pictures of plan 2.5, copied from ios/Data as they stand: every JPEG
// and PNG at its top (the shared stone, ground, sky and the rest), and each
// drawn place's own sheet of signs and cloths and its ground map (course 1
// has no map of its own: it uses ground_map; 7, 5 and 2 carry Places/Nmap,
// as World.swift dresses a place). About 18 MB in the APK; open on the
// phone a sheet and a map alone are about 45 MB with their smaller sizes,
// which is what the ASTC form below is for. Only the open place's sheet
// and map are kept on the phone (Picture.dress lets the last place's go).
val copyPictures by tasks.registering(Sync::class) {
    from(shared.resolve("Data")) {
        include("*.jpg", "*.png")
        exclude("Loading/**")
    }
    from(shared.resolve("Data/Places")) {
        include(placesCarried.flatMap {
            if (it == 1) listOf("1.jpg") else listOf("$it.jpg", "${it}map.png")
        })
        into("Places")
    }
    into(assets.resolve("pictures"))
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
        URI(url).toURL().openStream().use { input -> tgz.outputStream().use { input.copyTo(it) } }
        val untar = ProcessBuilder("tar", "-xzf", tgz.path, "-C", into.path, "filament/bin/${exe.name}")
            .redirectErrorStream(true).start()
        val said = untar.inputStream.readBytes().decodeToString()
        check(untar.waitFor() == 0 && exe.isFile) { "matc could not be taken from $url: $said" }
        exe.setExecutable(true)
    }
    if ("win" in os || "mac" in os) return exe
    // Filament 1.82's Linux matc wants GLIBC_2.43 (its libm symbols), and the
    // GitHub ubuntu-24.04 runner has glibc 2.39, so matc will not even start
    // there: "version `GLIBC_2.43' not found". That is what made every Android
    // workflow run fail from the first matc push (runs #6-#15). The workflow
    // file cannot be changed from here (see above), so when matc does not run
    // as it stands, the build takes one pinned newer glibc (Debian's libc6
    // 2.44, checked by sha256) into the build folder and runs matc through
    // that glibc's own loader. Nothing is installed on the machine.
    val probe = ProcessBuilder(exe.path, "--help").redirectErrorStream(true).start()
    probe.inputStream.readBytes()
    if (probe.waitFor() == 0) return exe
    val wrapped = into.resolve("matc-wrapped")
    if (wrapped.canExecute()) return wrapped
    val glibc = into.resolve("glibc")
    val lib = glibc.resolve("usr/lib/x86_64-linux-gnu")
    val loader = lib.resolve("ld-linux-x86-64.so.2")
    if (!loader.isFile) {
        glibc.mkdirs()
        val deb = into.resolve("libc6_2.44-7_amd64.deb")
        val url = "https://ftp.debian.org/debian/pool/main/g/glibc/libc6_2.44-7_amd64.deb"
        println("matc does not run on this glibc; taking a newer one from $url")
        URI(url).toURL().openStream().use { input -> deb.outputStream().use { input.copyTo(it) } }
        val sha = MessageDigest.getInstance("SHA-256")
            .digest(deb.readBytes()).joinToString("") { "%02x".format(it) }
        check(sha == "cc840db481ca03b3f9f124e099248c39ffc77355b81fffc194f9a8333badc0a0") {
            "the glibc taken from $url is not the pinned one (sha256 $sha)"
        }
        val unpack = ProcessBuilder("dpkg-deb", "-x", deb.path, glibc.path)
            .redirectErrorStream(true).start()
        val said = unpack.inputStream.readBytes().decodeToString()
        check(unpack.waitFor() == 0 && loader.isFile) { "glibc could not be unpacked: $said" }
    }
    wrapped.writeText("#!/bin/sh\nexec \"${loader.path}\" --library-path \"${lib.path}\" \"${exe.path}\" \"\$@\"\n")
    wrapped.setExecutable(true)
    return wrapped
}

val compileMaterials = fileTree(rootDir.resolve("materials")) { include("*.mat") }.map { source ->
    val made = assets.resolve("materials/${source.nameWithoutExtension}.filamat")
    tasks.register("compile${source.nameWithoutExtension.replaceFirstChar { it.uppercase() }}Material") {
        inputs.file(source)
        outputs.file(made)
        outputs.upToDateWhen { false } // small, and a mistake must never hide behind an old file
        doLast {
            made.parentFile.mkdirs()
            // Mobile OpenGL only, as the app asks Filament for OpenGL alone.
            // A .mat with a mistake makes matc fail, and that fails the build.
            val run = ProcessBuilder(matc().path, "-p", "mobile", "-a", "opengl", "-o", made.path, source.path)
                .redirectErrorStream(true).start()
            val said = run.inputStream.readBytes().decodeToString()
            if (said.isNotBlank()) println(said)
            check(run.waitFor() == 0 && made.isFile) { "matc failed on ${source.name}" }
        }
    }
}

// ASTC pictures (plan 2.5, second half). Off unless the build is told
// -PastcPictures=true: the JPEG and PNG files above are the first form,
// to see that everything is right, and they stay in the APK as the way
// back for a phone without ASTC. When it is on, each picture also gets a
// .astcpack beside it (the format is AstcPack in Pictures.kt): every
// smaller size, made here by halving, each encoded by astcenc.
//
// The encoder is Arm's astcenc, pinned at 5.7.1 like matc is pinned:
// ASTCENC (a Gradle property or an environment variable), or
// tools/astcenc in android/, or on the PATH; if it is nowhere, the build
// takes the pinned release archive and checks it against the sha256 Arm
// publishes with the release before opening it. A picture that does not
// encode, or encodes to the wrong size, fails the build.
//
// Blocks, by what a picture is for (Pictures.block says the same, and the
// pack carries its block so a disagreement is caught on the phone): 4x4
// for the normal pictures, the maps whose colours are numbers, the sky,
// the cut-out leaves and feathers, and a place's sheet of signs; 6x6 for
// stone, ground and the rest. Numbers are encoded linear (-cl), colours
// as sRGB (-cs), by the same name rule as World.swift.
val astcPictures = providers.gradleProperty("astcPictures").orNull == "true"

fun pictureIsLinear(name: String): Boolean {
    val base = name.substringAfterLast('/')
    return base.endsWith("_n") || base.startsWith("ground_") ||
        base.endsWith("map") || base == "sky0" || base == "clouds"
}

fun pictureBlock(name: String): Int {
    val base = name.substringAfterLast('/')
    return when {
        base.endsWith("_n") || base.endsWith("map") -> 4
        base in setOf("sky0", "leaves", "feathers") -> 4
        name.startsWith("Places/") -> 4
        else -> 6
    }
}

val pictureFiles: List<Pair<String, File>> = buildList {
    shared.resolve("Data").listFiles()
        ?.filter { it.isFile && (it.extension == "jpg" || it.extension == "png") }
        ?.sortedBy { it.name }
        ?.forEach { add(it.nameWithoutExtension to it) }
    for (course in placesCarried) {
        add("Places/$course" to shared.resolve("Data/Places/$course.jpg"))
        if (course != 1) add("Places/${course}map" to shared.resolve("Data/Places/${course}map.png"))
    }
}

val astcencGiven = (providers.gradleProperty("ASTCENC").orNull ?: System.getenv("ASTCENC"))?.let { file(it) }
    ?: rootDir.resolve("tools/astcenc").takeIf { it.canExecute() }
    ?: System.getenv("PATH")?.split(File.pathSeparator)?.map { File(it, "astcenc") }?.firstOrNull { it.canExecute() }

fun astcenc(): File {
    astcencGiven?.takeIf { it.canExecute() }?.let { return it }
    val os = System.getProperty("os.name").lowercase()
    val arm = System.getProperty("os.arch").lowercase() in setOf("aarch64", "arm64")
    // Asset names and checksums as published with the 5.7.1 release.
    val (archive, sha256) = when {
        "win" in os && arm -> "astcenc-5.7.1-windows-arm64.zip" to "2d8f4084fd2d5d88e5caca1c6c1fe6916f053510b26ec0be0bf12bef9ffe99dd"
        "win" in os -> "astcenc-5.7.1-windows-x64.zip" to "117ed7cc2b0cc4f3d5774eaa1bde3a2ba75695c2f490e84e4a08d1726c963db8"
        "mac" in os -> "astcenc-5.7.1-macos-universal.zip" to "cb2dd75e33fcc12ebaae9e2230649e30da10c152b029a6d2f3440f6d45ed5c45"
        arm -> "astcenc-5.7.1-linux-arm64.zip" to "d87287e02e3fd335334dace5a6a1ffcb705ed5aa9d5a5c5624fa50860f665fde"
        else -> "astcenc-5.7.1-linux-x64.zip" to "f1d576f0801e7701548da78d782f4bf70dfde3673a238d1a2ac0ebd3511b2f37"
    }
    val into = layout.buildDirectory.dir("astcenc").get().asFile
    val wanted = listOf(
        "astcenc-sse4.1", "astcenc-avx2", "astcenc-neon", "astcenc",
        "astcenc-sse4.1.exe", "astcenc-avx2.exe", "astcenc-neon.exe", "astcenc.exe",
    )
    fun found(): File? = into.walkTopDown().firstOrNull { it.isFile && it.name in wanted }
    found()?.takeIf { it.canExecute() }?.let { return it }
    into.mkdirs()
    val zip = into.resolve(archive)
    val url = "https://github.com/ARM-software/astc-encoder/releases/download/5.7.1/$archive"
    println("astcenc was not found; taking it from $url")
    URI(url).toURL().openStream().use { input -> zip.outputStream().use { input.copyTo(it) } }
    val digest = MessageDigest.getInstance("SHA-256")
    zip.inputStream().use { input ->
        val chunk = ByteArray(64 * 1024)
        while (true) {
            val read = input.read(chunk)
            if (read < 0) break
            digest.update(chunk, 0, read)
        }
    }
    val got = digest.digest().joinToString("") { "%02x".format(it) }
    check(got == sha256) { "$archive is not the pinned astcenc 5.7.1: sha256 $got, published $sha256" }
    ZipInputStream(zip.inputStream()).use { entries ->
        while (true) {
            val entry = entries.nextEntry ?: break
            if (!entry.isDirectory) {
                val out = into.resolve(entry.name)
                check(out.canonicalPath.startsWith(into.canonicalPath)) { "astcenc archive entry escapes: ${entry.name}" }
                out.parentFile.mkdirs()
                out.outputStream().use { entries.copyTo(it) }
            }
            entries.closeEntry()
        }
    }
    val exe = found() ?: error("no astcenc executable in $archive")
    exe.setExecutable(true)
    return exe
}

val makeAstcPictures by tasks.registering {
    onlyIf { astcPictures }
    mustRunAfter(copyPictures) // the Sync would otherwise sweep the packs away
    inputs.files(pictureFiles.map { it.second })
    inputs.property("astcPictures", astcPictures)
    outputs.files(pictureFiles.map { assets.resolve("pictures/${it.first}.astcpack") })
    doLast {
        val encoder = astcenc()
        val work = layout.buildDirectory.dir("astc-work").get().asFile
        work.mkdirs()
        for ((name, source) in pictureFiles) {
            val linear = pictureIsLinear(name)
            val block = pictureBlock(name)
            val image = ImageIO.read(source)
                ?: error("$name: ${source.name} could not be read as a picture")
            // Every smaller size, halved from the one before, as the GPU
            // would make them: colours averaged in linear light and
            // weighted by alpha (so cut-out leaves do not bleed), numbers
            // averaged as they stand, normals made unit again.
            val levels = ArrayList<BufferedImage>()
            levels += image
            while (true) {
                val before = levels.last()
                if (before.width == 1 && before.height == 1) break
                val w = maxOf(1, before.width / 2)
                val h = maxOf(1, before.height / 2)
                val dots = before.getRGB(0, 0, before.width, before.height, null, 0, before.width)
                val next = BufferedImage(w, h, BufferedImage.TYPE_INT_ARGB)
                val out = IntArray(w * h)
                fun channel(dot: Int, shift: Int): Double {
                    val v = (dot shr shift and 255) / 255.0
                    return if (linear) v else Math.pow(v, 2.2)
                }
                fun pack(r: Double, g: Double, b: Double, a: Double): Int {
                    fun byte(v: Double): Int {
                        val shown = if (linear) v else Math.pow(v.coerceIn(0.0, 1.0), 1.0 / 2.2)
                        return (shown.coerceIn(0.0, 1.0) * 255).toInt().coerceIn(0, 255)
                    }
                    return (byte(a) shl 24) or (byte(r) shl 16) or (byte(g) shl 8) or byte(b)
                }
                for (y in 0 until h) {
                    for (x in 0 until w) {
                        var r = 0.0; var g = 0.0; var b = 0.0; var a = 0.0; var weight = 0.0
                        for (dy in 0..1) {
                            for (dx in 0..1) {
                                val sx = minOf(before.width - 1, x * 2 + dx)
                                val sy = minOf(before.height - 1, y * 2 + dy)
                                val dot = dots[sy * before.width + sx]
                                val alpha = (dot ushr 24 and 255) / 255.0
                                val wgt = if (linear) 1.0 else maxOf(alpha, 0.001)
                                r += channel(dot, 16) * wgt
                                g += channel(dot, 8) * wgt
                                b += channel(dot, 0) * wgt
                                a += alpha
                                weight += wgt
                            }
                        }
                        r /= weight; g /= weight; b /= weight; a /= 4.0
                        if (name.substringAfterLast('/').endsWith("_n")) {
                            val nx = r * 2 - 1; val ny = g * 2 - 1; val nz = b * 2 - 1
                            val length = Math.sqrt(nx * nx + ny * ny + nz * nz)
                            if (length > 1e-6) {
                                r = (nx / length + 1) / 2
                                g = (ny / length + 1) / 2
                                b = (nz / length + 1) / 2
                            }
                        }
                        out[y * w + x] = pack(r, g, b, a)
                    }
                }
                next.setRGB(0, 0, w, h, out, 0, w)
                levels += next
            }
            val encoded = levels.mapIndexed { level, picture ->
                val png = work.resolve("level.png")
                val astc = work.resolve("level.astc")
                check(ImageIO.write(picture, "png", png)) { "$name: no PNG writer" }
                val run = ProcessBuilder(
                    encoder.path, if (linear) "-cl" else "-cs",
                    png.path, astc.path, "${block}x$block", "-medium",
                ).redirectErrorStream(true).start()
                val said = run.inputStream.readBytes().decodeToString()
                check(run.waitFor() == 0 && astc.isFile) { "astcenc failed on $name size $level: $said" }
                val bytes = astc.readBytes()
                // The .astc head is 16 bytes: magic, block, then the size
                // in 24-bit little-endian. The pack keeps only the blocks.
                check(bytes.size > 16 && bytes[4].toInt() == block && bytes[5].toInt() == block) {
                    "$name size $level: astcenc wrote a ${bytes[4]}x${bytes[5]} block, asked for ${block}x$block"
                }
                fun size24(at: Int) = (bytes[at].toInt() and 255) or
                    ((bytes[at + 1].toInt() and 255) shl 8) or ((bytes[at + 2].toInt() and 255) shl 16)
                check(size24(7) == picture.width && size24(10) == picture.height) {
                    "$name size $level: astcenc wrote ${size24(7)}x${size24(10)}, asked for ${picture.width}x${picture.height}"
                }
                val want = ((picture.width + block - 1) / block) * ((picture.height + block - 1) / block) * 16
                check(bytes.size - 16 == want) { "$name size $level: ${bytes.size - 16} bytes of blocks, $want expected" }
                bytes.copyOfRange(16, bytes.size)
            }
            val made = assets.resolve("pictures/$name.astcpack")
            made.parentFile.mkdirs()
            made.outputStream().use { out ->
                fun u16(v: Int) { out.write(v and 255); out.write(v shr 8 and 255) }
                fun u32(v: Int) { for (k in 0..3) out.write(v shr (8 * k) and 255) }
                out.write("AST1".toByteArray())
                u16(image.width); u16(image.height)
                out.write(block); out.write(if (linear) 1 else 0); out.write(levels.size); out.write(0)
                for (level in encoded) u32(level.size)
                for (level in encoded) out.write(level)
            }
            println("$name: ${image.width}x${image.height} ${if (linear) "linear" else "sRGB"} ${block}x$block, ${levels.size} sizes, ${made.length()} bytes")
        }
    }
}

// After makeAstcPictures is declared, so the name resolves.
tasks.named("preBuild") { dependsOn(copyCourses, copyPlace, copyOthers, copyCat, copyPictures, copyLoading, copyCity, copySounds, checkWords, compileMaterials, makeAstcPictures) }

// Every task above writes into the one shared assets folder, so their
// outputs overlap: Gradle refuses to run tasks whose outputs overlap
// without a declared order between them, and the Sync tasks would sweep
// away files a later task put in their folder (copyPlace would take
// places/city.mesh, copyPictures pictures/Places/city.jpg). One fixed
// order settles both: the folder-owning Sync tasks first, then the two
// Copy tasks that write into the shared root and into those folders,
// then the materials and the ASTC packs that live beside the pictures.
val assetOrder = listOf(copyCat, copyCourses, copyPlace, copyOthers, copyLoading, copySounds, copyPictures, copyCity)
assetOrder.zipWithNext { before, after -> after.configure { mustRunAfter(before) } }
compileMaterials.forEach { it.configure { mustRunAfter(copyCity) } }
makeAstcPictures.configure { mustRunAfter(copyCity) }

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
    // Sounds open where they lie; the places are already squeezed with bare
    // deflate and the pictures are JPEG/PNG, so squeezing them again in the
    // APK would only cost the build and the install time for no weight.
    androidResources { noCompress += listOf("wav", "mp3", "mesh", "things", "jpg", "png") }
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
