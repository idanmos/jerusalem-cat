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
import com.google.android.filament.RenderableManager
import com.google.android.filament.Renderer
import com.google.android.filament.SwapChain
import com.google.android.filament.VertexBuffer
import com.google.android.filament.VertexBuffer.AttributeType
import com.google.android.filament.VertexBuffer.VertexAttribute
import com.google.android.filament.Viewport
import com.google.android.filament.android.UiHelper
import com.google.android.filament.filamat.MaterialBuilder
import com.jerusalemcat.play.D3
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.sin

/** Everything that Filament draws. Made, used and closed on the main thread. */
class Picture(surface: SurfaceView, plain: ByteBuffer) {
    private class Mesh(val points: VertexBuffer, val corners: IndexBuffer, val box: Box)

    // OpenGL, because the material is made for it alone
    private val engine = Engine.create(Engine.Backend.OPENGL)
    private val renderer = engine.createRenderer()
    private val scene = engine.createScene()
    private val view = engine.createView()
    private val camera = engine.createCamera(EntityManager.get().create())
    private val material = Material.Builder().payload(plain, plain.remaining()).build(engine)
    private val paint = material.createInstance()
    private val sky = IndirectLight.Builder().irradiance(1, floatArrayOf(0.75f, 0.85f, 1f)).intensity(30_000f).build(engine)
    private val sun = EntityManager.get().create()
    private val helper = UiHelper(UiHelper.ContextErrorPolicy.DONT_CHECK)
    private var chain: SwapChain? = null

    private val meshes = ArrayList<Mesh>()
    private val things = ArrayList<Int>()
    private var cat = 0
    private var moving = listOf<Int>()
    private var items = arrayOf<Int>()
    private var itemsAt = arrayOf<D3?>()

    private var width = 1
    private var height = 1
    val aspect get() = width.toDouble() / height

    init {
        LightManager.Builder(LightManager.Type.DIRECTIONAL).color(1f, 0.92f, 0.8f).intensity(90_000f).direction(0.573f, -0.454f, -0.683f).build(engine, sun)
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

    /** Puts a run in the picture, in place of the one before. */
    fun show(run: Run) {
        clear()
        thing(mesh(Boxes.still(run.course)))
        cat = thing(mesh(Boxes.one(0.15, 0.2, 0.3, 0xE67E22)))
        moving = run.moving.map { q -> thing(mesh(Boxes().apply { plat(q, D3.zero, 0.0) })) }
        val pom = mesh(Boxes.one(0.2, 0.2, 0.2, 0xD9382E))
        items = Array(run.course.items.size) { thing(pom) }
        itemsAt = arrayOfNulls(items.size)
    }

    /** False when nothing was drawn: there is no surface, or the phone is still busy with the pictures before. */
    fun draw(run: Run, nanos: Long): Boolean {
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

    private fun thing(mesh: Mesh): Int {
        val e = EntityManager.get().create()
        RenderableManager.Builder(1).boundingBox(mesh.box).material(0, paint)
            .geometry(0, RenderableManager.PrimitiveType.TRIANGLES, mesh.points, mesh.corners)
            .castShadows(false).receiveShadows(false).build(engine, e)
        if (!engine.transformManager.hasComponent(e)) engine.transformManager.create(e)
        scene.addEntity(e)
        things += e
        return e
    }

    private fun mesh(b: Boxes): Mesh {
        val count = b.places.size / 3
        val bytes = ByteBuffer.allocateDirect(count * 32).order(ByteOrder.nativeOrder())
        for (i in 0 until count) {
            for (k in 0..2) bytes.putFloat(b.places[i * 3 + k])
            for (k in 0..3) bytes.putFloat(b.normals[i * 4 + k])
            for (k in 0..3) bytes.put(b.colours[i * 4 + k])
        }
        val points = VertexBuffer.Builder().vertexCount(count).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, 0, 32)
            .attribute(VertexAttribute.TANGENTS, 0, AttributeType.FLOAT4, 12, 32)
            .attribute(VertexAttribute.COLOR, 0, AttributeType.UBYTE4, 28, 32).normalized(VertexAttribute.COLOR)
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

    companion object {
        /** One lit material whose colour is in the points. Slow, so not on the main thread. */
        fun plain(): ByteBuffer {
            MaterialBuilder.init()
            val made = MaterialBuilder().name("Plain")
                .shading(MaterialBuilder.Shading.LIT)
                .require(MaterialBuilder.VertexAttribute.COLOR)
                .material("void material(inout MaterialInputs material) { prepareMaterial(material); material.baseColor = getColor(); material.roughness = 0.8; }")
                .platform(MaterialBuilder.Platform.MOBILE)
                .targetApi(MaterialBuilder.TargetApi.OPENGL)
                .variantFilter(UNUSED)
                .build()
            MaterialBuilder.shutdown()
            check(made.isValid) { "the material" }
            return made.buffer
        }

        /** The kinds of light and shape that no box here needs. Without them it is made much sooner. */
        private const val UNUSED = Material.UserVariantFilterBit.DYNAMIC_LIGHTING or Material.UserVariantFilterBit.SHADOW_RECEIVER or
            Material.UserVariantFilterBit.SKINNING or Material.UserVariantFilterBit.FOG or Material.UserVariantFilterBit.VSM or
            Material.UserVariantFilterBit.SSR or Material.UserVariantFilterBit.STE
    }
}
