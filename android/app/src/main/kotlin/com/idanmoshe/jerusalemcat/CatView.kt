package com.idanmoshe.jerusalemcat

import com.google.android.filament.Box
import com.google.android.filament.Engine
import com.google.android.filament.EntityManager
import com.google.android.filament.IndexBuffer
import com.google.android.filament.Material
import com.google.android.filament.MaterialInstance
import com.google.android.filament.RenderableManager
import com.google.android.filament.Scene
import com.google.android.filament.VertexBuffer
import com.google.android.filament.VertexBuffer.AttributeType
import com.google.android.filament.VertexBuffer.VertexAttribute
import com.jerusalemcat.play.Cape
import com.jerusalemcat.play.CatPose
import com.jerusalemcat.play.V3
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * The hero as Filament draws it: the skin once, the fur once a layer as instances of the
 * light body, the cape, and the shade under the belly. As CatBody in Scene/CatBody.swift,
 * with fur.mat doing in the vertex block what Fur.metal does in a compute step.
 *
 * Made, used and closed on the main thread, like Picture. It owns its materials, buffers
 * and entities and nothing else: Picture lends it the engine and the scene, and decides
 * when it is in the picture at all. Until then it costs the boxes nothing: it is only
 * made when the real cat is first asked for.
 *
 * [layers] is the trial of step 3.2: how many shells of fur stand on the skin. The skin
 * is layer 0 and the shells are 1 to layers, as on the iPhone, where a course takes 15.
 *
 * With a [coat] (1 to 4) it is another cat instead, a kitten of step 3.4: the
 * light body of that coat is its skin and its fur in one part, its eyes are a
 * part of their own, and there is no cape, as CatBody.other has it. The shade
 * under the belly is every cat's.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CatView(
    private val engine: Engine,
    private val scene: Scene,
    fur: ByteBuffer,
    cape: ByteBuffer,
    shade: ByteBuffer,
    body: CatBody,
    layers: Int = 10,
    private val coat: Int? = null,
) {
    private val furMaterial = Material.Builder().payload(fur, fur.remaining()).build(engine)
    private val capeMaterial = Material.Builder().payload(cape, cape.remaining()).build(engine)
    private val shadeMaterial = Material.Builder().payload(shade, shade.remaining()).build(engine)
    private val skinPaint = furMaterial.createInstance()
    private val furPaint = furMaterial.createInstance()
    private val capePaint = capeMaterial.createInstance().apply {
        setParameter("look", 1f, 1f, 1f, 1f) // a course in the day, as finish.glsl counts it
    }
    private val shadePaint = shadeMaterial.createInstance()

    private val skinPoints: VertexBuffer
    private val skinCorners: IndexBuffer
    private val furPoints: VertexBuffer
    private val furCorners: IndexBuffer
    private val eyesPoints: VertexBuffer?
    private val eyesCorners: IndexBuffer?
    private val capePoints: VertexBuffer
    private val capeCorners: IndexBuffer
    private val shadePoints: VertexBuffer
    private val shadeCorners: IndexBuffer
    // Two, taken in turn: Filament may still be reading the last one handed to it.
    private val capeBytes = Array(2) {
        ByteBuffer.allocateDirect(CAPE_POINTS * CAPE_POINT).order(ByteOrder.LITTLE_ENDIAN)
    }
    private var capeBuffer = 0

    private var skin = 0
    private var eyes = 0
    private var furEntity = 0
    private var furShown = true
    private var capeEntity = 0
    private var shadeEntity = 0
    private var shown = false
    private var capeShown = false

    var layers: Int = layers
        private set

    init {
        require(layers in 1..24) { "$layers layers of fur" }
        val skinPart = if (coat == null) body.heroSkin else body.otherBody(coat)
        val furPart = if (coat == null) body.heroFur else body.otherBody(coat)
        skinPoints = points(body, skinPart)
        skinCorners = corners(body.indices(skinPart, furry = false))
        furPoints = points(body, furPart)
        furCorners = corners(body.indices(furPart, furry = true))
        eyesPoints = coat?.let { points(body, body.otherEyes(it)) }
        eyesCorners = coat?.let { corners(body.indices(body.otherEyes(it), furry = false)) }
        capePoints = VertexBuffer.Builder().vertexCount(CAPE_POINTS).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, 0, CAPE_POINT)
            .attribute(VertexAttribute.TANGENTS, 0, AttributeType.FLOAT4, 12, CAPE_POINT)
            .attribute(VertexAttribute.UV0, 0, AttributeType.FLOAT2, 28, CAPE_POINT)
            .build(engine)
        capeCorners = corners(Cape.indices)
        shadePoints = shadePoints()
        shadeCorners = corners(intArrayOf(0, 1, 2, 0, 2, 3))

        skinPaint.setParameter("firstLayer", 0f)
        furPaint.setParameter("firstLayer", 1f)
        skin = entity(skinPoints, skinCorners, skinPaint, instances = 1, castShadow = true, receiveShadows = true, box = BODY_BOX)
        if (eyesPoints != null && eyesCorners != null) {
            eyes = entity(eyesPoints, eyesCorners, skinPaint, instances = 1, castShadow = false, receiveShadows = true, box = BODY_BOX)
        }
        furEntity = furEntity(layers)
        capeEntity = entity(capePoints, capeCorners, capePaint, instances = 1, castShadow = true, receiveShadows = true, box = EVERYWHERE)
        shadeEntity = entity(shadePoints, shadeCorners, shadePaint, instances = 1, castShadow = false, receiveShadows = false, box = SHADE_BOX)
    }

    /**
     * Another number of shells, for the trial. The count of instances is set when a
     * renderable is built, so the fur entity is made again; the buffers and the material
     * stay. Cheap, and only ever done between pictures at the player's asking.
     */
    fun setLayers(layers: Int) {
        require(layers in 1..24) { "$layers layers of fur" }
        if (layers == this.layers) return
        this.layers = layers
        val wasShown = shown && furShown
        if (wasShown) scene.remove(furEntity)
        engine.destroyEntity(furEntity)
        EntityManager.get().destroy(furEntity)
        furEntity = furEntity(layers)
        if (wasShown) scene.addEntity(furEntity)
    }

    /** In the picture or out of it. The orange box is Picture's to hide at the same moment. */
    fun setShown(shown: Boolean) {
        if (shown == this.shown) return
        this.shown = shown
        for (e in intArrayOf(skin, eyes)) {
            if (e == 0) continue
            if (shown) scene.addEntity(e) else scene.remove(e)
        }
        if (furShown) {
            if (shown) scene.addEntity(furEntity) else scene.remove(furEntity)
        }
        syncShade()
        if (!shown && capeShown) {
            scene.remove(capeEntity)
            capeShown = false
        }
    }

    /**
     * One picture of the cat. [time] is seconds, for the wind in the fur. [floor] is the
     * height of what is under the cat, for the shade, as CatBody.place finds it; [at] and
     * [yaw] are the cat's own place and facing, [swing] its lean, [size] how much larger
     * than life it is shown.
     */
    /** The fur shells alone: beyond 15 m a kitten keeps its skin and gives up its fur (plan 3.2). */
    fun setFurShown(shown: Boolean) {
        if (shown == furShown) return
        furShown = shown
        if (!this.shown) return
        if (shown) scene.addEntity(furEntity) else scene.remove(furEntity)
    }

    fun update(pose: CatPose, cape: Cape?, time: Float, floor: Float, at: V3, yaw: Float, swing: Float, size: Float = 1f, shadeScale: Float = size) {
        if (!shown) return
        val bones = FloatArray(28 * 16)
        for (i in 0 until 28) pose.skin[i].m.copyInto(bones, i * 16)
        for (paint in arrayOf(skinPaint, furPaint)) {
            // One array of 112 columns. If the count here is read as floats and not as
            // columns, this is the line the first build will name: then it is bones.size.
            paint.setParameter("bones", com.google.android.filament.MaterialInstance.FloatElement.FLOAT4, bones, 0, 112)
            paint.setParameter("layers", layers.toFloat())
            paint.setParameter("time", time)
            paint.setParameter("lid", pose.lid)
        }
        put(skin, pose.body.m)
        if (eyes != 0) put(eyes, pose.body.m)
        put(furEntity, pose.body.m)
        if (cape != null) wear(cape)
        placeShade(floor, at, yaw, swing, size, shadeScale)
    }

    fun close() {
        setShown(false)
        for (e in intArrayOf(skin, eyes, furEntity, capeEntity, shadeEntity)) {
            if (e == 0) continue
            engine.destroyEntity(e)
            EntityManager.get().destroy(e)
        }
        for (b in arrayOf(skinPoints, furPoints, capePoints, shadePoints)) engine.destroyVertexBuffer(b)
        eyesPoints?.let { engine.destroyVertexBuffer(it) }
        for (b in arrayOf(skinCorners, furCorners, capeCorners, shadeCorners)) engine.destroyIndexBuffer(b)
        eyesCorners?.let { engine.destroyIndexBuffer(it) }
        for (i in arrayOf(skinPaint, furPaint, capePaint, shadePaint)) engine.destroyMaterialInstance(i)
        for (m in arrayOf(furMaterial, capeMaterial, shadeMaterial)) engine.destroyMaterial(m)
    }

    private fun furEntity(layers: Int): Int =
        entity(furPoints, furCorners, furPaint, instances = layers, castShadow = false, receiveShadows = true, box = BODY_BOX)

    private fun entity(
        points: VertexBuffer,
        corners: IndexBuffer,
        paint: MaterialInstance,
        instances: Int,
        castShadow: Boolean,
        receiveShadows: Boolean,
        box: Box,
    ): Int {
        val e = EntityManager.get().create()
        RenderableManager.Builder(1).boundingBox(box).material(0, paint)
            .geometry(0, RenderableManager.PrimitiveType.TRIANGLES, points, corners)
            .instances(instances)
            .culling(false) // the cat is what the camera follows; its box in decimetres is not worth trusting
            .castShadows(castShadow).receiveShadows(receiveShadows).build(engine, e)
        if (!engine.transformManager.hasComponent(e)) engine.transformManager.create(e)
        return e
    }

    /** The cape is a small cloth, so its points are written here and not on the GPU. */
    private fun wear(cape: Cape) {
        val show = cape.points.isNotEmpty()
        if (show != capeShown) {
            capeShown = show
            if (show) scene.addEntity(capeEntity) else scene.remove(capeEntity)
        }
        if (!show) return
        val bytes = capeBytes[capeBuffer]
        capeBuffer = 1 - capeBuffer
        bytes.clear()
        for (p in cape.points) {
            bytes.putFloat(p.place.x); bytes.putFloat(p.place.y); bytes.putFloat(p.place.z)
            for (q in turnTo(p.normal)) bytes.putFloat(q)
            bytes.putFloat(p.uv.x); bytes.putFloat(p.uv.y)
        }
        bytes.flip()
        capePoints.setBufferAt(engine, 0, bytes)
    }

    /** Puts the shade where the cat is, as CatBody.place does. */
    private fun placeShade(floor: Float, at: V3, yaw: Float, swing: Float, size: Float, shadeScale: Float) {
        val high = at.y - floor
        val s = max(0.01f, 1f - high * 1.6f) * shadeScale
        val c = cos(yaw) * s
        val sn = sin(yaw) * s
        // Turned about y and made smaller as the cat rises, standing on the floor.
        // The plane is drawn in xz, so its own y is the world's y.
        val m = floatArrayOf(
            c, 0f, -sn, 0f,
            0f, s, 0f, 0f,
            sn, 0f, c, 0f,
            at.x * size, (floor + 0.008f) * size, at.z * size, 1f,
        )
        put(shadeEntity, m)
        shadeWanted = high < 0.6f && abs(swing) < 0.05f
        syncShade()
    }

    private var shadeWanted = true
    private var shadeInScene = false

    private fun syncShade() {
        val show = shown && shadeWanted
        if (show == shadeInScene) return
        shadeInScene = show
        if (show) scene.addEntity(shadeEntity) else scene.remove(shadeEntity)
    }

    private fun put(entity: Int, m: FloatArray) {
        val transforms = engine.transformManager
        transforms.setTransform(transforms.getInstance(entity), m)
    }

    private fun points(body: CatBody, part: CatBody.Part): VertexBuffer {
        val points = VertexBuffer.Builder().vertexCount(part.pointCount).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, CatBody.PLACE_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.TANGENTS, 0, AttributeType.FLOAT4, CatBody.QUATERNION_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.COLOR, 0, AttributeType.UBYTE4, CatBody.COLOUR_AT, CatBody.CONVERTED)
            .normalized(VertexAttribute.COLOR)
            .attribute(VertexAttribute.UV0, 0, AttributeType.FLOAT2, CatBody.UV0_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.UV1, 0, AttributeType.FLOAT2, CatBody.UV1_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.CUSTOM0, 0, AttributeType.FLOAT4, CatBody.COMB_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.CUSTOM1, 0, AttributeType.FLOAT4, CatBody.BONES_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.CUSTOM2, 0, AttributeType.FLOAT4, CatBody.WEIGHTS_AT, CatBody.CONVERTED)
            .attribute(VertexAttribute.CUSTOM3, 0, AttributeType.FLOAT4, CatBody.NORMAL_AT, CatBody.CONVERTED)
            .build(engine)
        points.setBufferAt(engine, 0, body.points(part))
        return points
    }

    private fun corners(indices: CatBody.Indices): IndexBuffer {
        val corners = IndexBuffer.Builder().indexCount(indices.count)
            .bufferType(if (indices.short) IndexBuffer.Builder.IndexType.USHORT else IndexBuffer.Builder.IndexType.UINT)
            .build(engine)
        corners.setBuffer(engine, indices.buffer)
        return corners
    }

    private fun corners(indices: IntArray): IndexBuffer {
        val bytes = ByteBuffer.allocateDirect(indices.size * 2).order(ByteOrder.LITTLE_ENDIAN)
        for (i in indices) bytes.putShort(i.toShort())
        val corners = IndexBuffer.Builder().indexCount(indices.size)
            .bufferType(IndexBuffer.Builder.IndexType.USHORT).build(engine)
        corners.setBuffer(engine, bytes.flip())
        return corners
    }

    /** A plane 0.6 by 0.6 in xz, uv 0 to 1 across it, facing up. */
    private fun shadePoints(): VertexBuffer {
        val bytes = ByteBuffer.allocateDirect(4 * 20).order(ByteOrder.LITTLE_ENDIAN)
        for ((x, z, u, v) in listOf(
            floatArrayOf(-0.3f, -0.3f, 0f, 0f), floatArrayOf(0.3f, -0.3f, 1f, 0f),
            floatArrayOf(0.3f, 0.3f, 1f, 1f), floatArrayOf(-0.3f, 0.3f, 0f, 1f),
        )) {
            bytes.putFloat(x); bytes.putFloat(0f); bytes.putFloat(z)
            bytes.putFloat(u); bytes.putFloat(v)
        }
        val points = VertexBuffer.Builder().vertexCount(4).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, 0, 20)
            .attribute(VertexAttribute.UV0, 0, AttributeType.FLOAT2, 12, 20)
            .build(engine)
        points.setBufferAt(engine, 0, bytes.flip())
        return points
    }

    companion object {
        private const val CAPE_POINTS = (Cape.across + 1) * (Cape.along + 1)
        private const val CAPE_POINT = 36 // place, the normal as a quaternion, uv

        // The resting body in decimetres, with room for the tail up and the legs out.
        // Culling is off, so this box only has to be honest, not tight.
        private val BODY_BOX = Box(0f, 1.85f, 1.0f, 1.4f, 2.2f, 4.6f)

        // The cape's points are in the world itself, so the box is as large as the city.
        private val EVERYWHERE = Box(0f, 0f, 0f, 7000f, 500f, 7000f)
        private val SHADE_BOX = Box(0f, 0f, 0f, 0.3f, 0.01f, 0.3f)

        /** The quaternion that turns +Z to [n], as Boxes.turnTo makes it for a box side. */
        private fun turnTo(n: V3): FloatArray {
            val length = sqrt(n.x * n.x + n.y * n.y + n.z * n.z)
            if (length < 1e-6f) return floatArrayOf(0f, 0f, 0f, 1f)
            val x = n.x / length
            val y = n.y / length
            val z = n.z / length
            if (z < -0.9999f) return floatArrayOf(1f, 0f, 0f, 0f)
            val l = sqrt(y * y + x * x + (1f + z) * (1f + z))
            return floatArrayOf(-y / l, x / l, 0f, (1f + z) / l)
        }
    }
}
