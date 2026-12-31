package com.idanmoshe.jerusalemcat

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
import com.google.android.filament.VertexBuffer
import com.google.android.filament.VertexBuffer.AttributeType
import com.google.android.filament.VertexBuffer.VertexAttribute
import com.google.android.filament.Viewport
import com.google.android.filament.android.UiHelper
import com.jerusalemcat.play.Cape
import com.jerusalemcat.play.CatPose
import com.jerusalemcat.play.CourseCat
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Runner
import com.jerusalemcat.play.V2
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.sin

/** Everything that Filament draws. Made, used and closed on the main thread.
 *  [plain] is the material of the boxes and [grey] the one material of a real
 *  place, both made in the build from materials/plain.mat and materials/grey.mat. */
class Picture(surface: SurfaceView, plain: ByteBuffer, grey: ByteBuffer) {
    private class Mesh(val points: VertexBuffer, val corners: IndexBuffer, val box: Box)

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
    private var realCat = false
    private var pose = CatPose()
    private var cape = Cape()
    private var shownCat: CourseCat? = null
    private var lastNanos = 0L
    private var time = 0f

    fun makeCat(fur: ByteBuffer, capeMat: ByteBuffer, shade: ByteBuffer, body: CatBody, layers: Int) {
        catView = CatView(engine, scene, fur, capeMat, shade, body, layers)
        catView!!.setShown(realCat)
        if (realCat && cat != 0) scene.remove(cat)
    }

    fun setRealCat(on: Boolean) {
        realCat = on
        catView?.setShown(on)
        if (cat != 0) if (on && catView != null) scene.remove(cat) else if (!on) scene.addEntity(cat)
    }

    fun setCatLayers(layers: Int) { catView?.setLayers(layers) }

    private var width = 1
    private var height = 1
    val aspect get() = width.toDouble() / height

    init {
        // The sun of World.swift: colour (1, 0.81, 0.61), towards (-0.573, 0.454, 0.683).
        LightManager.Builder(LightManager.Type.DIRECTIONAL).color(1f, 0.81f, 0.61f).intensity(90_000f).direction(0.573f, -0.454f, -0.683f).build(engine, sun)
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
            }
        }
        helper.attachTo(surface)
    }

    /** Puts a run in the picture, in place of the one before. With no [place],
     *  all that never moves is plain boxes; with one, it is the real shapes of
     *  the place in the one grey material. The cat, what moves and what is
     *  collected are boxes either way, for now. */
    fun show(run: Run, place: Pack? = null) {
        clear()
        shownCat = null; pose = CatPose(); cape = Cape() // a new run, not the last one's tail
        if (place == null) thing(mesh(Boxes.still(run.course))) else showPlace(place)
        cat = thing(mesh(Boxes.one(0.15, 0.2, 0.3, 0xE67E22)))
        if (realCat && catView != null) scene.remove(cat)
        moving = run.moving.map { q -> thing(mesh(Boxes().apply { plat(q, D3.zero, 0.0) })) }
        val pom = mesh(Boxes.one(0.2, 0.2, 0.2, 0xD9382E))
        items = Array(run.course.items.size) { thing(pom) }
        itemsAt = arrayOfNulls(items.size)
    }

    /** False when nothing was drawn: there is no surface, or the phone is still busy with the pictures before. */
    fun draw(run: Run, nanos: Long): Boolean {
        val dt = if (lastNanos == 0L) 1f / 60f else ((nanos - lastNanos) / 1e9f).coerceIn(0f, 0.05f)
        lastNanos = nanos
        if (realCat) catView?.let { view ->
            time += dt
            val shown = shownCat ?: CourseCat(run.course).also { shownCat = it }
            shown.follow(run.runner, run.slack, sitting = run.phase != Run.Phase.Running,
                dt = dt, events = run.takeEvents())
            pose.capeOpen = cape.open
            pose.update(dt, shown, CatPose.Act().apply { glad = run.phase != Run.Phase.Running })
            cape.update(dt, pose, gliding = shown.gliding && run.runner.state == Runner.State.air)
            view.update(pose, cape, time,
                floor = shown.floor(V2(shown.position.x, shown.position.z), shown.position.y + 0.1f),
                at = shown.position, yaw = shown.yaw, swing = shown.swing, size = CourseCat.size)
        }
        put(cat, run.seen[0], up = 0.2)
        for ((i, e) in moving.withIndex()) put(e, run.seen[i + 1])
        for ((i, o) in run.course.items.withIndex()) when {
            o.got -> if (items[i] != 0) { scene.remove(items[i]); items[i] = 0 }
            o.at !== itemsAt[i] -> { itemsAt[i] = o.at; put(items[i], Place(o.at, 0.0)) }
        }
        look(run.camera)
        val chain = chain ?: return false
        if (!helper.isReadyToRender || !renderer.beginFrame(chain, nanos)) return false
        renderer.render(view)
        renderer.endFrame()
        return true
    }

    fun close() {
        catView?.close()
        helper.detach()
        clear()
        scene.indirectLight = null
        engine.destroyEntity(sun)
        engine.destroyIndirectLight(sky)
        engine.destroyRenderer(renderer)
        engine.destroyView(view)
        engine.destroyScene(scene)
        engine.destroyMaterialInstance(paint)
        engine.destroyMaterial(material)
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
            thing(pieceMesh(place, piece), greyPaint, cast = piece.castShadow, receive = true)
        }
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
}
