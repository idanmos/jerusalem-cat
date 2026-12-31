package com.idanmoshe.jerusalemcat

import android.content.res.AssetManager
import android.view.Surface
import android.view.SurfaceView
import com.google.android.filament.Box
import com.google.android.filament.Camera
import com.google.android.filament.Engine
import com.google.android.filament.EntityManager
import com.google.android.filament.IndexBuffer
import com.google.android.filament.IndirectLight
import com.google.android.filament.LightManager
import com.google.android.filament.Material
import com.google.android.filament.MaterialInstance
import com.google.android.filament.RenderableManager
import com.google.android.filament.Renderer
import com.google.android.filament.SwapChain
import com.google.android.filament.Texture
import com.google.android.filament.VertexBuffer
import com.google.android.filament.VertexBuffer.AttributeType
import com.google.android.filament.VertexBuffer.VertexAttribute
import com.google.android.filament.Viewport
import com.google.android.filament.android.UiHelper
import com.jerusalemcat.play.Cape
import com.jerusalemcat.play.CatPose
import com.jerusalemcat.play.CourseCat
import com.jerusalemcat.play.CityCamera
import com.jerusalemcat.play.CityThinning
import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Runner
import com.jerusalemcat.play.V2
import com.jerusalemcat.play.V3
import com.jerusalemcat.play.Plat
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt

/** Everything that Filament draws. Made, used and closed on the main thread.
 *  [plain] is the material of the boxes and [grey] the one material of a real
 *  place, both made in the build from materials/plain.mat and materials/grey.mat. */
class Picture(private val surfaceView: SurfaceView, plain: ByteBuffer, grey: ByteBuffer) {
    private class Mesh(val points: VertexBuffer, val corners: IndexBuffer, val box: Box)

    /** A piece of the place in the scene, with what the budget needs. */
    private class Placed(val entity: Int, val budget: BudgetPiece, var shown: Boolean = true)

    /** An entity that comes and goes (a pomegranate, a flame). */
    private class Dyn(val entity: Int, var shown: Boolean = true)

    // OpenGL, because the material is made for it alone
    private val engine = Engine.create(Engine.Backend.OPENGL)
    private val renderer = engine.createRenderer()
    private val scene = engine.createScene()
    private val view = engine.createView()
    private val camera = engine.createCamera(EntityManager.get().create())
    private val material = Material.Builder().payload(plain, plain.remaining()).build(engine)
    private val paint = material.createInstance().apply {
        // plain.mat is the real plain surface and the boxes in one: boxes = 1 keeps
        // the boxes exactly as they were, look is the light of a course in the day
        // (x light from the walls, y sky, z haze, w 1 a course; see finish.glsl).
        // Every real material instance wants the same look set on it, and its
        // pictures bound by name, before it is drawn: an unset look is all zeroes,
        // which is no bounce and no haze, not the day.
        setParameter("look", 1f, 1f, 1f, 1f)
        setParameter("boxes", 1f)
    }
    private val greyMaterial = Material.Builder().payload(grey, grey.remaining()).build(engine)
    private val greyPaint = greyMaterial.createInstance()
    private val sky = IndirectLight.Builder().irradiance(1, floatArrayOf(0.75f, 0.85f, 1f)).intensity(30_000f).build(engine)
    private val sun = EntityManager.get().create()
    private val helper = UiHelper(UiHelper.ContextErrorPolicy.DONT_CHECK)
    private var chain: SwapChain? = null

    private val meshes = ArrayList<Mesh>()
    // The points and indices of one piece of a place, refilled piece by piece
    // while it is put in the picture, so the place is never held twice over.
    private var scratchPoints: ByteBuffer? = null
    private var scratchIndices: ByteBuffer? = null
    private val things = ArrayList<Int>()
    private var cat = 0
    private var moving = listOf<Int>()
    private var items = arrayOf<Int>()
    private var itemsAt = arrayOf<D3?>()

    // The real cat, made only when first asked for: until then the orange box
    // is the cat and the boxes gate test pays nothing for fur.
    private var catView: CatView? = null
    // The others of plan 3.4: the kittens (coats 2, 4, 3, as Run.swift
    // dresses them) and the dove, flocks and people. Made with the hero,
    // shown only with the real place; the boxes pay nothing for them.
    private var kittenViews: List<CatView> = emptyList()
    private var othersView: OthersView? = null
    private var realCat = false
    private var pose = CatPose()
    private var cape = Cape()
    private var shownCat: CourseCat? = null
    private var catTime = 0f

    fun makeCat(fur: ByteBuffer, capeMat: ByteBuffer, shade: ByteBuffer, body: CatBody, layers: Int) {
        catView = CatView(engine, scene, fur, capeMat, shade, body, layers)
        catView!!.setShown(realCat)
        // A kitten's fur and shade materials are its own instances of the same
        // payloads; the payload buffers are read again from the start.
        kittenViews = listOf(2, 4, 3).map { coat ->
            CatView(
                engine, scene,
                fur.duplicate().apply { rewind() }, capeMat.duplicate().apply { rewind() },
                shade.duplicate().apply { rewind() }, body,
                layers = quality.kittenLayers, coat = coat,
            )
        }
        if (realCat && cat != 0) scene.remove(cat)
    }

    /** The dove, flocks and people, from their packs in ios/Data/Places. */
    fun makeOthers(dove: Pack, pigeons: Pack, people: Pack) {
        othersView = OthersView(engine, scene, dove, pigeons, people, ::paintFor, realMaterials["person"])
        othersView!!.setShown(realCat)
    }

    fun setRealCat(on: Boolean) {
        realCat = on
        catView?.setShown(on)
        othersView?.setShown(on)
        if (!on) for (view in kittenViews) view.setShown(false)
        if (cat != 0) if (on && catView != null) scene.remove(cat) else if (!on) scene.addEntity(cat)
    }

    fun setCatLayers(layers: Int) { catView?.setLayers(layers) }

    // The real materials of a place (plan 2.4), one instance a name, made when
    // the real place is first chosen. A piece whose material is not here, or
    // whose pictures failed to bind, falls back to grey: never drawn unbound.
    private val realMaterials = HashMap<String, Material>()
    private val realPaints = HashMap<String, MaterialInstance>()

    // The glow balls of a course (a lantern's flame and halo, a kit's beam):
    // one material, an instance a colour, as CourseThings.swift makes them.
    // No pack holds a shape for them, on any course, so they are balls.
    private val glowPaints = HashMap<String, MaterialInstance>()

    fun makeMaterials(
        assets: AssetManager, payloads: Map<String, ByteBuffer>,
        sheet: String = "Places/1", map: String = "ground_map",
    ) {
        for ((name, payload) in payloads) {
            if (name in realPaints || (name == "glow" && glowPaints.isNotEmpty())) continue
            runCatching {
                val material = Material.Builder().payload(payload, payload.remaining()).build(engine)
                if (name == "glow") {
                    // Colour and strength, the iPhone's numbers: flame, halo, beam.
                    for ((kind, colour) in mapOf(
                        "flame" to floatArrayOf(3.2f, 1.7f, 0.5f, 1f),
                        "halo" to floatArrayOf(1.6f, 0.75f, 0.22f, 0.34f),
                        "beam" to floatArrayOf(1.5f, 1.2f, 0.7f, 0.22f),
                    )) {
                        glowPaints[kind] = material.createInstance().apply {
                            setParameter("glowColor", colour[0], colour[1], colour[2], colour[3])
                        }
                    }
                    realMaterials[name] = material
                    return@runCatching
                }
                val instance = material.createInstance()
                if (name !in setOf("person", "shade", "city")) {
                    instance.setParameter("look", 1f, 1f, 1f, 1f) // a course in the day
                }
                if (name == "plain") instance.setParameter("boxes", 0f)
                for (sampler in SAMPLERS[name].orEmpty()) {
                    val pictureName = when (sampler) {
                        "sheet" -> sheet
                        "ground_map" -> map
                        else -> sampler
                    }
                    Pictures.bind(instance, sampler, pictureName, picture(assets, pictureName), quality)
                }
                realMaterials[name] = material
                realPaints[name] = instance
            } // a material that will not build or bind leaves its pieces grey
        }
    }

    /**
     * Dresses the materials in one place's own pictures, as `dress` in
     * World.swift: cloth and sign take its sheet, ground takes its map
     * (`Places/Nmap`, or `ground_map` for Nahlaot). The last place's sheet
     * and map are then let go - each is 2048 square, about 22 MB open with
     * its smaller sizes, and a weak phone cannot keep four places' worth.
     * The city's sheet stays: the map screen comes back to it. If a picture
     * will not load, nothing is let go, so no bound texture is destroyed.
     */
    fun dress(assets: AssetManager, sheet: String, map: String) {
        val dressed = runCatching {
            for (name in listOf("cloth", "sign")) {
                realPaints[name]?.let { Pictures.bind(it, "sheet", sheet, picture(assets, sheet), quality) }
            }
            realPaints["ground"]?.let {
                Pictures.bind(it, "ground_map", map, picture(assets, map), quality)
            }
        }.isSuccess
        if (!dressed) return
        val keep = setOf(sheet, map, "Places/city")
        for (name in pictures.keys.filter { it.startsWith("Places/") && it !in keep }) {
            pictures.remove(name)?.let { engine.destroyTexture(it) }
        }
    }

    private fun paintFor(material: String): MaterialInstance = realPaints[material] ?: greyPaint

    /** The level this run is drawn at (plan 2.6). Changed only between
     *  runs, through [applyQuality]; a run keeps its level throughout. */
    var quality: Quality = Quality.Low
        private set
    private var lowStep = false
    private var fixedWidth = -1
    private var fixedHeight = -1

    private val placed = ArrayList<Placed>()
    private var culledAt: D3? = null
    private var cullAgain = true

    // The things of 2.7 in the real place; empty in the boxes.
    private var poms = listOf<Pair<Course.Item, List<Dyn>>>()
    private var goldens = listOf<Pair<Course.Item, List<Dyn>>>() // a course may hide two (5 and 7 do)
    private var lamps = listOf<Triple<Course.Item, Dyn, Dyn>>()
    private var lampLit = DoubleArray(0)
    private var beams = listOf<Pair<Course.Item, Dyn>>()
    private var awnings = listOf<Pair<Plat, List<Dyn>>>()
    private var awningDip = DoubleArray(0)
    private var awningSpeed = DoubleArray(0)
    private var baskets = listOf<Pair<com.jerusalemcat.play.Rope, List<Dyn>>>()
    private var wheels = listOf<Dyn?>()
    private var wheelAngle = DoubleArray(0)
    private var wheelAt = DoubleArray(0)
    private var bouncesSeen = 0
    private var time = 0.0
    private var lastNanos = 0L

    private val pictures = HashMap<String, Texture>()
    private val stoneMaterials = ArrayList<Pair<MaterialInstance, String>>()

    private var width = 1
    private var height = 1
    val aspect get() = width.toDouble() / height

    init {
        // The sun of World.swift: colour (1, 0.81, 0.61), towards (-0.573, 0.454, 0.683).
        LightManager.Builder(LightManager.Type.DIRECTIONAL).color(1f, 0.81f, 0.61f).intensity(90_000f).direction(0.573f, -0.454f, -0.683f).castShadows(true).build(engine, sun)
        scene.addEntity(sun)
        scene.indirectLight = sky
        view.scene = scene
        view.camera = camera
        renderer.clearOptions = Renderer.ClearOptions(0.35, 0.6, 0.9, 1.0, 0, true, true)

        helper.renderCallback = object : UiHelper.RendererCallback {
            override fun onNativeWindowChanged(surface: Surface) {
                chain?.let(engine::destroySwapChain)
                chain = engine.createSwapChain(surface, helper.swapChainFlags)
            }
            override fun onDetachedFromSurface() {
                chain?.let(engine::destroySwapChain)
                chain = null
                engine.flushAndWait() // Android takes the surface back as soon as this returns
            }
            override fun onResized(width: Int, height: Int) {
                this@Picture.width = max(1, width)
                this@Picture.height = max(1, height)
                view.viewport = Viewport(0, 0, this@Picture.width, this@Picture.height)
                sizeSurface()
            }
        }
        helper.attachTo(surfaceView)
        applyQuality(quality, lowStep)
    }

    /** Puts a run in the picture, in place of the one before. With no [place],
     *  all that never moves is plain boxes, with the flat roofs beside the
     *  way under them; with one, it is the real shapes of the place in the
     *  one grey material, and with [thingsPack] the things of the course
     *  (pomegranates, lanterns, awnings, baskets) in their real shapes,
     *  grey for now. The cat and what moves are boxes either way. */
    fun show(run: Run, place: Pack? = null, thingsPack: Pack? = null) {
        clear()
        shownCat = null; pose = CatPose(); cape = Cape() // a new run, not the last one's tail
        time = 0.0
        lastNanos = 0L
        bouncesSeen = run.bounces
        if (place == null) {
            thing(mesh(Boxes.still(run.course)))
            thing(mesh(Boxes.flatRoofs(run.course)))
        } else {
            showPlace(place)
            cull(run.camera.position, run.camera.target)
        }
        cat = thing(mesh(Boxes.one(0.15, 0.2, 0.3, 0xE67E22)))
        if (realCat && catView != null) scene.remove(cat)
        moving = run.moving.map { q -> thing(mesh(Boxes().apply { plat(q, D3.zero, 0.0) })) }
        if (place != null && thingsPack != null) {
            showThings(run, thingsPack)
            items = emptyArray()
            itemsAt = emptyArray()
        } else {
            val pom = mesh(Boxes.one(0.2, 0.2, 0.2, 0xD9382E))
            items = Array(run.course.items.size) { thing(pom) }
            itemsAt = arrayOfNulls(items.size)
        }
    }

    /**
     * The small city of the map screen (plan step 4.4), in place of a run:
     * city.mesh in its own unlit material, thinned on the low level
     * (CityThinning), with no cat and nothing that moves. The pack is
     * not kept: its points are in the picture once this returns, and
     * the caller lets the 43 MB of it go.
     */
    fun showCity(city: Pack) {
        clear()
        shownCat = null
        time = 0.0
        lastNanos = 0L
        cat = 0
        moving = emptyList()
        items = emptyArray()
        itemsAt = emptyArray()
        showPlace(city)
        cityEye = null
    }

    private var cityEye: V3? = null

    /**
     * One picture of the city, looked at by [camera]. The caller asks
     * only while the camera glides or a finger holds it, and a few
     * pictures when the map opens: at rest the map draws nothing, where
     * the iPhone's still draws at the full rate (TASKS.md).
     */
    fun drawCity(camera: CityCamera, nanos: Long): Boolean {
        val eye = camera.position
        val moved = cityEye?.let {
            val d = eye - it
            d.x * d.x + d.y * d.y + d.z * d.z > 1f
        } ?: true
        if (moved || cullAgain) {
            cityEye = eye
            cullAgain = false
            val pieces = placed.map {
                CityThinning.Piece(
                    it.budget.name,
                    it.budget.triangles,
                    V3(it.budget.centre.x.toFloat(), it.budget.centre.y.toFloat(), it.budget.centre.z.toFloat()),
                )
            }
            val keep = CityThinning.select(
                pieces, eye,
                CityThinning.budget(quality == Quality.Low, quality == Quality.Middle),
            )
            for ((i, piece) in placed.withIndex()) {
                if (keep[i] == piece.shown) continue
                piece.shown = keep[i]
                if (keep[i]) scene.addEntity(piece.entity) else scene.remove(piece.entity)
            }
        }
        camera.aspect = aspect.toFloat()
        this.camera.setProjection(CityCamera.FIELD.toDouble(), aspect, 0.05, 1000.0, Camera.Fov.VERTICAL)
        val at = camera.target
        this.camera.lookAt(eye.x.toDouble(), eye.y.toDouble(), eye.z.toDouble(), at.x.toDouble(), at.y.toDouble(), at.z.toDouble(), 0.0, 1.0, 0.0)
        val chain = chain ?: return false
        if (!helper.isReadyToRender || !renderer.beginFrame(chain, nanos)) return false
        renderer.render(view)
        renderer.endFrame()
        return true
    }

    /**
     * The level for the next run (plan 2.6): the size of the picture, the
     * sun's shadow reach and map, the triangle budget (applied in [cull]),
     * and the stone's second look on every material that asked for it.
     * Called between runs, never during one.
     */
    fun applyQuality(level: Quality, lowStep: Boolean) {
        quality = level
        this.lowStep = lowStep
        for (view in kittenViews) view.setLayers(level.kittenLayers)
        cullAgain = true
        val lights = engine.lightManager
        val instance = lights.getInstance(sun)
        // From the values the light already holds, so nothing else about
        // its shadow is reset by asking for a bigger map.
        val options = lights.getShadowOptions(instance)
        options.mapSize = level.shadowMap
        options.shadowFar = level.shadowFar
        options.shadowFarHint = level.shadowFar
        lights.setShadowOptions(instance, options)
        for ((material, parameter) in stoneMaterials) {
            material.setParameter(parameter, if (level.stoneSecondLook) 1f else 0f)
        }
        sizeSurface()
    }

    /** A stone material of plan 2.4 registers here, and is told at once
     *  and at every change of level whether to take its second look. */
    fun stoneSecondLook(material: MaterialInstance, parameter: String = "secondLook") {
        stoneMaterials += material to parameter
        material.setParameter(parameter, if (quality.stoneSecondLook) 1f else 0f)
    }

    /** A picture of plan 2.5, loaded once and kept; see Pictures. The
     *  materials lane binds it with Pictures.bind at this picture's level. */
    fun picture(assets: AssetManager, name: String): Texture =
        pictures.getOrPut(name) { Pictures.load(engine, assets, name) }

    /** Renders into a smaller surface on Low, which Android stretches to
     *  the view; the touch pad and the words are other views, untouched. */
    private fun sizeSurface() {
        val viewWidth = surfaceView.width
        val viewHeight = surfaceView.height
        if (viewWidth <= 0 || viewHeight <= 0) return
        val scale = quality.resolutionScale(viewWidth, viewHeight, lowStep)
        val wantWidth = if (scale >= 1f) 0 else max(1, (viewWidth * scale).toInt())
        val wantHeight = if (scale >= 1f) 0 else max(1, (viewHeight * scale).toInt())
        if (wantWidth == fixedWidth && wantHeight == fixedHeight) return
        fixedWidth = wantWidth
        fixedHeight = wantHeight
        surfaceView.holder.setFixedSize(wantWidth, wantHeight)
    }

    /** False when nothing was drawn: there is no surface, or the phone is still busy with the pictures before. */
    fun draw(run: Run, nanos: Long): Boolean {
        val dt = if (lastNanos == 0L) 0.0 else minOf(0.1, (nanos - lastNanos) / 1e9)
        lastNanos = nanos
        time += dt
        if (realCat) catView?.let { view ->
            catTime += dt.toFloat()
            val shown = shownCat ?: CourseCat(run.course).also { shownCat = it }
            shown.follow(run.runner, run.slack, sitting = run.phase != Run.Phase.Running,
                dt = dt.toFloat(), events = run.takeEvents())
            pose.capeOpen = cape.open
            pose.update(dt.toFloat(), shown, CatPose.Act().apply { glad = run.phase != Run.Phase.Running })
            cape.update(dt.toFloat(), pose, gliding = shown.gliding && run.runner.state == Runner.State.air)
            view.update(pose, cape, catTime,
                floor = shown.floor(V2(shown.position.x, shown.position.z), shown.position.y + 0.1f),
                at = shown.position, yaw = shown.yaw, swing = shown.swing, size = CourseCat.size)
        }
        if (realCat) drawOthers(run, dt)
        put(cat, run.seen[0], up = 0.2)
        for ((i, e) in moving.withIndex()) put(e, run.seen[i + 1])
        for ((i, o) in run.course.items.withIndex()) {
            if (i >= items.size) break
            when {
                o.got -> if (items[i] != 0) { scene.remove(items[i]); items[i] = 0 }
                o.at !== itemsAt[i] -> { itemsAt[i] = o.at; put(items[i], Place(o.at, 0.0)) }
            }
        }
        if (poms.isNotEmpty() || goldens.isNotEmpty() || lamps.isNotEmpty() || beams.isNotEmpty() ||
            awnings.isNotEmpty() || baskets.isNotEmpty()
        ) {
            drawThings(run, dt)
        }
        if (placed.isNotEmpty()) {
            val eye = run.camera.position
            val moved = culledAt?.let { hypot3(it, eye) > 4.0 } ?: true
            if (cullAgain || moved) cull(eye, run.camera.target)
        }
        look(run.camera)
        val chain = chain ?: return false
        if (!helper.isReadyToRender || !renderer.beginFrame(chain, nanos)) return false
        renderer.render(view)
        renderer.endFrame()
        return true
    }

    /**
     * The kittens, dove, flocks and people of plan 3.4, in the real place
     * only. A waiting kitten past 70 m is not drawn (Run.swift), on Low only
     * the nearest kitten is seen (the plan), and past 15 m a kitten keeps
     * its skin and gives up its fur. The dove, flocks and people cull
     * themselves in OthersView.
     */
    private fun drawOthers(run: Run, dt: Double) {
        othersView?.show(run, quality, run.camera.position)
        val home = run.phase == Run.Phase.Home
        val order = run.kittens.indices.sortedBy { i ->
            val kit = run.kittens[i]
            val at = kit.cat.position * CourseCat.size
            hypot(at.x - run.catAt.x.toFloat(), at.z - run.catAt.z.toFloat())
        }
        val seen = order.take(quality.kittensSeen).toSet()
        for ((i, kit) in run.kittens.withIndex()) {
            val view = kittenViews.getOrNull(i) ?: continue
            val at = kit.cat.position * CourseCat.size
            val far = hypot(at.x - run.catAt.x.toFloat(), at.z - run.catAt.z.toFloat())
            val show = i in seen && (home || kit.item.got || far < 70f)
            view.setShown(show)
            if (!show) continue
            view.setFurShown(far < 15f || home)
            view.update(
                kit.pose, cape = null, time = catTime,
                floor = kit.cat.floor(V2(kit.cat.position.x, kit.cat.position.z), kit.cat.position.y + 0.1f),
                at = kit.cat.position, yaw = kit.cat.yaw, swing = kit.cat.swing,
                size = CourseCat.size, shadeScale = 0.5f * CourseCat.size,
            )
        }
    }

    private fun hypot3(a: D3, b: D3): Double {
        val d = a - b
        return sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
    }

    /** The triangle budget of the level, applied to the place's pieces.
     *  What is given up leaves the scene whole, shadow and all; what
     *  comes back is put back. Asked again only when the eye has moved
     *  four metres, so a run does not churn the scene every frame. */
    private fun cull(eye: D3, target: D3) {
        culledAt = eye
        cullAgain = false
        val forward = target - eye
        val length = sqrt(forward.x * forward.x + forward.y * forward.y + forward.z * forward.z)
        if (length < 1e-6) return
        val keep = TriangleBudget.select(
            placed.map { it.budget }, eye,
            D3(forward.x / length, forward.y / length, forward.z / length), quality,
        )
        for ((i, piece) in placed.withIndex()) {
            if (keep[i] == piece.shown) continue
            piece.shown = keep[i]
            if (keep[i]) scene.addEntity(piece.entity) else scene.remove(piece.entity)
        }
    }

    fun close() {
        catView?.close()
        for (view in kittenViews) view.close()
        othersView?.close()
        helper.detach()
        clear()
        for (texture in pictures.values) engine.destroyTexture(texture)
        pictures.clear()
        scene.indirectLight = null
        engine.destroyEntity(sun)
        engine.destroyIndirectLight(sky)
        engine.destroyRenderer(renderer)
        engine.destroyView(view)
        engine.destroyScene(scene)
        engine.destroyMaterialInstance(paint)
        engine.destroyMaterial(material)
        for (instance in realPaints.values) engine.destroyMaterialInstance(instance)
        for (instance in glowPaints.values) engine.destroyMaterialInstance(instance)
        for (material in realMaterials.values) engine.destroyMaterial(material)
        engine.destroyMaterialInstance(greyPaint)
        engine.destroyMaterial(greyMaterial)
        engine.destroyCameraComponent(camera.entity)
        EntityManager.get().destroy(sun)
        EntityManager.get().destroy(camera.entity)
        engine.destroy()
    }

    private fun clear() {
        for (e in things) { scene.remove(e); engine.destroyEntity(e); EntityManager.get().destroy(e) }
        for (m in meshes) { engine.destroyVertexBuffer(m.points); engine.destroyIndexBuffer(m.corners) }
        things.clear()
        meshes.clear()
        placed.clear()
        culledAt = null
        cullAgain = true
        poms = emptyList(); goldens = emptyList(); lamps = emptyList(); beams = emptyList()
        awnings = emptyList(); baskets = emptyList(); wheels = emptyList()
    }

    private fun look(c: CourseCamera) {
        c.aspect = aspect
        camera.setProjection(c.field, aspect, 0.25, 2000.0, Camera.Fov.VERTICAL)
        val x = c.target.x - c.position.x
        val z = c.target.z - c.position.z
        val lean = sin(c.tilt) / hypot(x, z)
        camera.lookAt(c.position.x, c.position.y, c.position.z, c.target.x, c.target.y, c.target.z, z * lean, cos(c.tilt), -x * lean)
    }

    private fun put(entity: Int, at: Place, up: Double = 0.0) {
        val c = cos(at.yaw).toFloat()
        val s = sin(at.yaw).toFloat()
        val m = floatArrayOf(c, 0f, -s, 0f, 0f, 1f, 0f, 0f, s, 0f, c, 0f, at.p.x.toFloat(), (at.p.y + up).toFloat(), at.p.z.toFloat(), 1f)
        val transforms = engine.transformManager
        transforms.setTransform(transforms.getInstance(entity), m)
    }

    /** One entity a piece, with the corners from its head as its box, so that
     *  what is not seen is not drawn. Only close pieces cast a shadow, and
     *  never the ground: that is already in the piece (Pack.Piece.castShadow). */
    private fun showPlace(place: Pack) {
        for (piece in place.pieces) {
            if (piece.pointCount == 0 || piece.indexCount == 0) continue
            val entity = thing(pieceMesh(place, piece), paintFor(piece.material), cast = piece.castShadow, receive = true)
            placed += Placed(
                entity,
                BudgetPiece(
                    piece.material, piece.close, piece.indexCount / 3,
                    D3(piece.low.x.toDouble(), piece.low.y.toDouble(), piece.low.z.toDouble()),
                    D3(piece.high.x.toDouble(), piece.high.y.toDouble(), piece.high.z.toDouble()),
                    piece.name,
                ),
            )
        }
    }


    /**
     * The things of the course in their real shapes (plan 2.7), grey until
     * the materials of 2.4 land. One mesh a piece of the pack, shared by
     * every place that shape stands: 183 pomegranates are 183 entities
     * over one mesh, and only those in sight are in the scene. A shape
     * the pack does not hold (awning4 to awning6 on course 1) is simply
     * not drawn, as on the iPhone.
     */
    private fun showThings(run: Run, pack: Pack) {
        val shapes = HashMap<String, MutableList<Pair<Mesh, String>>>()
        for (piece in pack.pieces) {
            if (piece.pointCount == 0 || piece.indexCount == 0) continue
            shapes.getOrPut(Things.shapeOf(piece.name)) { ArrayList() } += pieceMesh(pack, piece) to piece.material
        }
        fun make(shape: String): List<Dyn> =
            (shapes[shape] ?: emptyList()).map { (mesh, material) ->
                Dyn(thing(mesh, paintFor(material), cast = true, receive = true))
            }

        val pomItems = run.course.items.filter { it.kind == Course.Item.Kind.pom }
        poms = pomItems.map { it to make("pom") }
        goldens = run.course.items.filter { it.kind == Course.Item.Kind.secret }.map { it to make("golden") }
        // A lantern and a kit have no shape in any pack: on the iPhone they
        // are balls of glow, and here too when the glow material was made;
        // the plain boxes of the same size are the way back if it was not.
        val ballMesh = mesh(Boxes.ball(0xFF9A3C))
        val boxMeshes = HashMap<Int, Mesh>()
        fun glowThing(kind: String, colour: Int): Dyn {
            val paint = glowPaints[kind]
            return if (paint != null) Dyn(thing(ballMesh, paint))
            else Dyn(thing(boxMeshes.getOrPut(colour) { mesh(Boxes.one(1.0, 1.0, 1.0, colour)) }))
        }
        val lampItems = run.course.items.filter { it.kind == Course.Item.Kind.lamp }
        lamps = lampItems.map { Triple(it, glowThing("flame", 0xFF9A3C), glowThing("halo", 0xB35C1E)) }
        lampLit = DoubleArray(lamps.size)
        beams = run.course.items.filter { it.kind == Course.Item.Kind.kit }
            .map { it to glowThing("beam", 0xE8D9A8) }
        val tramp = run.course.plats.filter { it.kind == Plat.Kind.tramp }
        awnings = tramp.mapIndexed { i, q -> q to make("awning$i") }
        awningDip = DoubleArray(awnings.size)
        awningSpeed = DoubleArray(awnings.size)
        baskets = run.course.ropes.map { it to make("basket") }
        wheels = run.course.ropes.map { make("wheel").firstOrNull() }
        wheelAngle = DoubleArray(baskets.size)
        wheelAt = DoubleArray(baskets.size) { run.course.ropes[it].at }
    }

    private fun drawThings(run: Run, dt: Double) {
        val eye = run.camera.position
        val home = run.phase == Run.Phase.Home
        for ((i, pair) in poms.withIndex()) {
            val at = Things.pom(pair.first, i, time, eye, home)
            for (dyn in pair.second) putAt(dyn, at)
        }
        for ((item, dyns) in goldens) {
            val at = Things.golden(item, time)
            for (dyn in dyns) putAt(dyn, at)
        }
        val homeSeconds = if (home) run.ended else null
        for ((i, lamp) in lamps.withIndex()) {
            val want = if (Things.lampLit(lamp.first, run.seen[0].p, homeSeconds)) 1.0 else 0.0
            lampLit[i] += (want - lampLit[i]) * Things.ease(4.0, dt)
            putAt(lamp.second, Things.flame(lamp.first, i, time, lampLit[i]))
            putAt(lamp.third, Things.halo(lamp.first, i, time, lampLit[i]))
        }
        for ((item, dyn) in beams) putAt(dyn, Things.beam(item, time))
        if (run.bounces != bouncesSeen) {
            bouncesSeen = run.bounces
            val i = awnings.indexOfFirst { it.first === run.bouncePlat }
            if (i >= 0) awningSpeed[i] = 9.0
        }
        for ((i, pair) in awnings.withIndex()) {
            val (plat, dyns) = pair
            if (run.onPlat === plat) awningSpeed[i] += 26.0 * dt
            awningSpeed[i] += (-awningDip[i] * 170.0 - awningSpeed[i] * 9.0) * dt
            awningDip[i] += awningSpeed[i] * dt
            val at = Things.awning(plat.x, plat.y, plat.z, awningDip[i])
            for (dyn in dyns) putAt(dyn, at)
        }
        for ((i, pair) in baskets.withIndex()) {
            val (rope, dyns) = pair
            val at = Things.basket(rope, i, time, run.onRope === rope)
            for (dyn in dyns) putAt(dyn, at)
            wheels[i]?.let { wheel ->
                wheelAngle[i] += (wheelAt[i] - rope.at) * rope.length * 4.0
                wheelAt[i] = rope.at
                putAt(wheel, at, pitch = wheelAngle[i])
            }
        }
    }

    /** Puts a thing where Things says, or takes it out of the scene. The
     *  turn is yaw about the up axis, then lean about the forward axis,
     *  then pitch about the side axis, as CourseThings.swift composes it. */
    private fun putAt(dyn: Dyn, at: Things.At, pitch: Double = 0.0) {
        if (at.shown != dyn.shown) {
            dyn.shown = at.shown
            if (at.shown) scene.addEntity(dyn.entity) else scene.remove(dyn.entity)
        }
        if (!at.shown) return
        val cy = cos(at.yaw); val sy = sin(at.yaw)
        val cl = cos(at.lean); val sl = sin(at.lean)
        val cp = cos(pitch); val sp = sin(pitch)
        // Ry(yaw) * Rz(lean) * Rx(pitch) * scale, column by column.
        val m = floatArrayOf(
            (cy * cl * at.scale).toFloat(), (sl * at.scale).toFloat(), (-sy * cl * at.scale).toFloat(), 0f,
            ((-cy * sl * cp + sy * sp) * at.scaleY).toFloat(), (cl * cp * at.scaleY).toFloat(),
            ((sy * sl * cp + cy * sp) * at.scaleY).toFloat(), 0f,
            ((cy * sl * sp + sy * cp) * at.scale).toFloat(), (-cl * sp * at.scale).toFloat(),
            ((-sy * sl * sp + cy * cp) * at.scale).toFloat(), 0f,
            at.p.x.toFloat(), at.p.y.toFloat(), at.p.z.toFloat(), 1f,
        )
        val transforms = engine.transformManager
        transforms.setTransform(transforms.getInstance(dyn.entity), m)
    }

    private fun pieceMesh(place: Pack, piece: Pack.Piece): Mesh {
        // The 40 bytes of a point as Pack makes them: place, the quaternion of
        // the normal and tangent as 4 normalized shorts, uv0, colour, uv1.
        // The grey material reads none of uv0, colour and uv1 yet (plan 2.3),
        // but the points carry them, so the buffer says where they lie.
        val points = VertexBuffer.Builder().vertexCount(piece.pointCount).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, Pack.PLACE_AT, Pack.CONVERTED)
            .attribute(VertexAttribute.TANGENTS, 0, AttributeType.SHORT4, Pack.QUATERNION_AT, Pack.CONVERTED)
            .normalized(VertexAttribute.TANGENTS)
            .attribute(VertexAttribute.UV0, 0, AttributeType.FLOAT2, Pack.UV0_AT, Pack.CONVERTED)
            .attribute(VertexAttribute.COLOR, 0, AttributeType.UBYTE4, Pack.COLOUR_AT, Pack.CONVERTED)
            .normalized(VertexAttribute.COLOR)
            .attribute(VertexAttribute.UV1, 0, AttributeType.FLOAT2, Pack.UV1_AT, Pack.CONVERTED)
            .build(engine)
        scratchPoints = room(scratchPoints, piece.pointCount * Pack.CONVERTED)
        points.setBufferAt(engine, 0, place.points(piece, scratchPoints))
        val corners = IndexBuffer.Builder().indexCount(piece.indexCount)
            .bufferType(if (piece.shortIndices) IndexBuffer.Builder.IndexType.USHORT else IndexBuffer.Builder.IndexType.UINT)
            .build(engine)
        scratchIndices = room(scratchIndices, piece.indexCount * if (piece.shortIndices) 2 else 4)
        corners.setBuffer(engine, place.indices(piece, scratchIndices))
        // Filament takes the points and indices away on its own thread and
        // reads them there, so the scratch buffers may only be filled again
        // once that is done. Waiting here, piece by piece, is what makes
        // reusing them safe; it is paid once, while the place is loaded.
        engine.flushAndWait()
        val low = piece.low
        val high = piece.high
        val box = Box(
            (low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2,
            (high.x - low.x) / 2, (high.y - low.y) / 2, (high.z - low.z) / 2,
        )
        return Mesh(points, corners, box).also { meshes += it }
    }

    /** Room for [bytes] in a scratch buffer, grown when a piece needs more. */
    private fun room(scratch: ByteBuffer?, bytes: Int): ByteBuffer =
        if (scratch != null && scratch.capacity() >= bytes) scratch
        else ByteBuffer.allocateDirect(bytes)

    private fun thing(mesh: Mesh, paint: MaterialInstance = this.paint, cast: Boolean = false, receive: Boolean = false): Int {
        val e = EntityManager.get().create()
        RenderableManager.Builder(1).boundingBox(mesh.box).material(0, paint)
            .geometry(0, RenderableManager.PrimitiveType.TRIANGLES, mesh.points, mesh.corners)
            .castShadows(cast).receiveShadows(receive).build(engine, e)
        if (!engine.transformManager.hasComponent(e)) engine.transformManager.create(e)
        scene.addEntity(e)
        things += e
        return e
    }

    private fun mesh(b: Boxes): Mesh {
        val count = b.places.size / 3
        // 48 bytes a point: place, the normal as a quaternion, colour, then uv0 and
        // uv1, which the boxes do not use but plain.mat requires, as a real piece
        // carries them (Pack.CONVERTED is the same parts in 40 bytes, with the
        // quaternion as shorts). The zeroes are never read while boxes = 1.
        val bytes = ByteBuffer.allocateDirect(count * 48).order(ByteOrder.nativeOrder())
        for (i in 0 until count) {
            for (k in 0..2) bytes.putFloat(b.places[i * 3 + k])
            for (k in 0..3) bytes.putFloat(b.normals[i * 4 + k])
            for (k in 0..3) bytes.put(b.colours[i * 4 + k])
            repeat(4) { bytes.putFloat(0f) } // uv0, uv1
        }
        val points = VertexBuffer.Builder().vertexCount(count).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, 0, 48)
            .attribute(VertexAttribute.TANGENTS, 0, AttributeType.FLOAT4, 12, 48)
            .attribute(VertexAttribute.COLOR, 0, AttributeType.UBYTE4, 28, 48).normalized(VertexAttribute.COLOR)
            .attribute(VertexAttribute.UV0, 0, AttributeType.FLOAT2, 32, 48)
            .attribute(VertexAttribute.UV1, 0, AttributeType.FLOAT2, 40, 48)
            .build(engine)
        points.setBufferAt(engine, 0, bytes.flip())
        val order = ByteBuffer.allocateDirect(b.corners.size * 4).order(ByteOrder.nativeOrder())
        for (i in b.corners) order.putInt(i)
        val corners = IndexBuffer.Builder().indexCount(b.corners.size).bufferType(IndexBuffer.Builder.IndexType.UINT).build(engine)
        corners.setBuffer(engine, order.flip())

        fun side(k: Int) = (k until b.places.size step 3).map { b.places[it] }.let { (it.min() + it.max()) / 2 to (it.max() - it.min()) / 2 }
        val (x, y, z) = List(3, ::side)
        return Mesh(points, corners, Box(x.first, y.first, z.first, x.second, y.second, z.second)).also { meshes += it }
    }

    private companion object {
        // The pictures each material wants, by sampler name, as its .mat declares
        // them (android/materials/README.md). sheet is the place's own sheet.
        val SAMPLERS = mapOf(
            "ashlar" to listOf("ashlar", "block_n", "clouds"),
            "bark" to listOf("dirt", "dirt_n"),
            "city" to listOf("sheet"),
            "cloth" to listOf("sheet"),
            "facade" to listOf("block", "block_n", "clouds"),
            "feather" to listOf("feathers"),
            "ground" to listOf("dirt", "pave_n", "ground_light", "pave", "asph", "clouds", "ground_map"),
            "hill" to listOf("clouds"),
            "leaf" to listOf("leaves"),
            "plaster" to listOf("plaster", "plaster_n", "clouds"),
            "prop" to listOf("props"),
            "roof" to listOf("roof", "roof_n", "clouds"),
            "sign" to listOf("sheet"),
            "sky" to listOf("sky0"),
            "tiles" to listOf("rtile", "rtile_n", "clouds"),
            "wall" to listOf("block", "block_n", "clouds"),
            "water" to listOf("clouds"),
            "wood" to listOf("wood", "wood_n"),
        )
    }
}
