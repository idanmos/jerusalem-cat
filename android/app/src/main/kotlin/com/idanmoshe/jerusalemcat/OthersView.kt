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
import com.jerusalemcat.play.Birds
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Figure
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/**
 * The dove, the flocks and the people as Filament draws them (plan step 3.4),
 * from Places/birds.things, Places/pigeons.things and Places/people.things in
 * ios/Data, as Scene/BirdBodies.swift and Scene/PeopleBodies.swift draw them.
 * The kittens are CatViews, in Picture. Their rules are in Play/Birds.swift
 * and Play/Passers.swift (Birds.kt, Passers.kt); this only shows them.
 *
 * Made once, when the real place is first asked for, and kept: the shapes are
 * the same on every course. A wing is one shape for both sides, the left one
 * mirrored, and a stage of the beat is swapped into the wing's entity with
 * setGeometryAt instead of an entity a stage. What is far, or beyond the
 * level's share of the flock, leaves the scene whole.
 *
 * Agent: Pixel (Muse by Meta)
 */
class OthersView(
    private val engine: Engine,
    private val scene: Scene,
    dovePack: Pack,
    pigeonPack: Pack,
    peoplePack: Pack,
    private val paintFor: (String) -> MaterialInstance,
    personMaterial: Material?,
) {
    private class Mesh(val points: VertexBuffer, val corners: IndexBuffer, val box: Box, val triangles: Int)

    /** An entity that comes and goes, as Picture's Dyn. */
    private inner class Dyn(val entity: Int) {
        var shown = false
        fun show(shown: Boolean) {
            if (shown == this.shown) return
            this.shown = shown
            if (shown) scene.addEntity(entity) else scene.remove(entity)
        }
        fun put(m: FloatArray) {
            val transforms = engine.transformManager
            transforms.setTransform(transforms.getInstance(entity), m)
        }
    }

    /** A bird's body with its two wings; standing, a pigeon is another body, with legs. */
    private inner class BirdBody(shapes: Map<String, List<Mesh>>, coat: Int?) {
        private val flying: List<Dyn>
        private val standing: List<Dyn>
        private val legs: List<Dyn>
        private val tucked: List<Dyn>
        private val reach: List<Dyn>
        private val wings: List<Dyn> // the two sides, the left mirrored
        private var wing: String? = null
        private val shapes = shapes

        init {
            fun make(shape: String): List<Dyn> =
                (shapes[shape] ?: emptyList()).map { mesh -> Dyn(entity(mesh, paintFor(materialOf(shape, mesh)))) }
            flying = make(coat?.let { "fly.$it" } ?: "dove")
            standing = coat?.let { make("stand.$it") } ?: emptyList()
            legs = coat?.let { make("legs") } ?: emptyList()
            tucked = if (coat == null) make("dove.tucked") else emptyList()
            reach = if (coat == null) make("dove.reach") else emptyList()
            // The wing entities start on any stage; the first show swaps in the right one.
            val first = shapes.keys.firstOrNull { it.startsWith("beat.") || it.startsWith("flap.") }
            wings = if (first == null) emptyList() else shapes.getValue(first).flatMap { mesh ->
                listOf(Dyn(entity(mesh, paintFor(materialOf(first, mesh)))), Dyn(entity(mesh, paintFor(materialOf(first, mesh)))))
            }
        }

        fun show(look: Birds.Look, carries: Boolean = false) {
            val flyingShown = look.wing != null
            for (dyn in flying) { dyn.show(flyingShown); if (flyingShown) dyn.put(matrix(look)) }
            for (dyn in standing) { dyn.show(!flyingShown); if (!flyingShown) dyn.put(matrix(look)) }
            val legsAt = look.legs
            for (dyn in legs) { dyn.show(legsAt != null); if (legsAt != null) dyn.put(matrix(legsAt)) }
            for (dyn in tucked) { dyn.show(flyingShown && !carries); if (flyingShown && !carries) dyn.put(matrix(look)) }
            for (dyn in reach) { dyn.show(flyingShown && carries); if (flyingShown && carries) dyn.put(matrix(look)) }
            if (look.wing != null && look.wing != wing) {
                wing = look.wing
                val meshes = shapes[look.wing] ?: emptyList()
                // One entity a piece a side; a stage with fewer pieces than the
                // last leaves the extra entities with nothing to draw.
                for ((i, dyn) in wings.withIndex()) {
                    val mesh = meshes.getOrNull(i / 2)
                    val renderable = engine.renderableManager
                    val instance = renderable.getInstance(dyn.entity)
                    if (mesh == null) {
                        renderable.setGeometryAt(instance, 0, RenderableManager.PrimitiveType.TRIANGLES, mesh0Points, mesh0Corners, 0, 0)
                    } else {
                        renderable.setGeometryAt(instance, 0, RenderableManager.PrimitiveType.TRIANGLES, mesh.points, mesh.corners)
                        renderable.setAxisAlignedBoundingBox(instance, mesh.box)
                        renderable.setMaterialInstanceAt(instance, 0, paintFor(materialOf(look.wing, mesh)))
                    }
                }
            }
            for ((i, dyn) in wings.withIndex()) {
                dyn.show(flyingShown)
                if (flyingShown) dyn.put(matrix(look, mirror = i % 2 == 1))
            }
        }

        fun hide() {
            wing = null
            for (dyn in flying + standing + legs + tucked + reach + wings) dyn.show(false)
        }

        fun close() {
            hide()
            for (dyn in flying + standing + legs + tucked + reach + wings) {
                engine.destroyEntity(dyn.entity)
                EntityManager.get().destroy(dyn.entity)
            }
        }
    }

    private val meshes = ArrayList<Mesh>()
    private val doveShapes: Map<String, List<Mesh>>
    private val pigeonShapes: Map<String, List<Mesh>>
    private val peopleShapes: Map<String, List<Mesh>>
    private val materialOfPiece = HashMap<Mesh, String>()
    private val dove: BirdBody
    private var pigeons: List<BirdBody> = emptyList()
    // A person: the full body and the light far one, and a paint of their own,
    // because person.mat's pose is set per person.
    private val peoplePaints = ArrayList<MaterialInstance>()
    private val peopleBodies = ArrayList<Pair<List<Dyn>, List<Dyn>>>()
    private var shown = false

    // An empty geometry, for a wing stage with fewer pieces than the entity
    // was made with: nothing drawn, and no entity churn.
    private val mesh0Points: VertexBuffer
    private val mesh0Corners: IndexBuffer

    init {
        doveShapes = shapesOf(dovePack)
        pigeonShapes = shapesOf(pigeonPack)
        peopleShapes = shapesOf(peoplePack)
        mesh0Points = VertexBuffer.Builder().vertexCount(1).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, 0, Pack.CONVERTED)
            .build(engine)
        mesh0Corners = IndexBuffer.Builder().indexCount(0)
            .bufferType(IndexBuffer.Builder.IndexType.USHORT).build(engine)
        dove = BirdBody(doveShapes, coat = null)
        if (personMaterial != null) {
            // Paints and bodies are made for the most people a level asks for
            // (High, 32); a run with fewer simply shows fewer of them.
            repeat(MAX_PEOPLE) { peoplePaints.add(personMaterial.createInstance()) }
        }
    }

    private fun materialOf(shape: String, mesh: Mesh): String = materialOfPiece[mesh] ?: "plain"

    private fun shapesOf(pack: Pack): Map<String, List<Mesh>> {
        val shapes = HashMap<String, MutableList<Mesh>>()
        for (piece in pack.pieces) {
            if (piece.pointCount == 0 || piece.indexCount == 0) continue
            val mesh = meshOf(pack, piece)
            materialOfPiece[mesh] = piece.material
            shapes.getOrPut(Things.shapeOf(piece.name)) { ArrayList() }.add(mesh)
        }
        return shapes
    }

    private fun meshOf(pack: Pack, piece: Pack.Piece): Mesh {
        val points = VertexBuffer.Builder().vertexCount(piece.pointCount).bufferCount(1)
            .attribute(VertexAttribute.POSITION, 0, AttributeType.FLOAT3, Pack.PLACE_AT, Pack.CONVERTED)
            .attribute(VertexAttribute.TANGENTS, 0, AttributeType.SHORT4, Pack.QUATERNION_AT, Pack.CONVERTED)
            .normalized(VertexAttribute.TANGENTS)
            .attribute(VertexAttribute.UV0, 0, AttributeType.FLOAT2, Pack.UV0_AT, Pack.CONVERTED)
            .attribute(VertexAttribute.COLOR, 0, AttributeType.UBYTE4, Pack.COLOUR_AT, Pack.CONVERTED)
            .normalized(VertexAttribute.COLOR)
            .attribute(VertexAttribute.UV1, 0, AttributeType.FLOAT2, Pack.UV1_AT, Pack.CONVERTED)
            .build(engine)
        points.setBufferAt(engine, 0, pack.points(piece))
        val corners = IndexBuffer.Builder().indexCount(piece.indexCount)
            .bufferType(if (piece.shortIndices) IndexBuffer.Builder.IndexType.USHORT else IndexBuffer.Builder.IndexType.UINT)
            .build(engine)
        corners.setBuffer(engine, pack.indices(piece))
        val low = piece.low
        val high = piece.high
        val box = Box(
            (low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2,
            (high.x - low.x) / 2, (high.y - low.y) / 2, (high.z - low.z) / 2,
        )
        return Mesh(points, corners, box, piece.indexCount / 3).also { meshes += it }
    }

    private fun entity(mesh: Mesh, paint: MaterialInstance): Int {
        val e = EntityManager.get().create()
        RenderableManager.Builder(1).boundingBox(mesh.box).material(0, paint)
            .geometry(0, RenderableManager.PrimitiveType.TRIANGLES, mesh.points, mesh.corners)
            .castShadows(true).receiveShadows(true).build(engine, e)
        if (!engine.transformManager.hasComponent(e)) engine.transformManager.create(e)
        return e
    }

    fun setShown(shown: Boolean) {
        if (shown == this.shown) return
        this.shown = shown
        if (!shown) {
            dove.hide()
            for (body in pigeons) body.hide()
            for ((full, far) in peopleBodies) for (dyn in full + far) dyn.show(false)
        }
    }

    /**
     * One picture of the others. [eye] is where the camera is, for what is too
     * far to draw: a pigeon past 60 m (40 on Low) and a person past the
     * level's reach leave the scene, as BirdBodies and PeopleBodies leave
     * them. On Low half of each flock is drawn, and a person is always the
     * light far body.
     */
    fun show(run: Run, quality: Quality, eye: D3) {
        if (!shown) return
        dove.show(run.birds.dove.look, carries = run.birds.dove.carries)
        if (pigeons.size != run.birds.pigeons.size) {
            for (body in pigeons) body.close()
            pigeons = run.birds.pigeons.map { BirdBody(pigeonShapes, it.coat) }
        }
        val reach = if (quality == Quality.Low) 40.0 else 60.0
        for ((i, bird) in run.birds.pigeons.withIndex()) {
            val d = bird.p - eye
            val seen = i % quality.flockShare == 0 && hypot(d.x, hypot(d.y, d.z)) < reach
            if (seen) pigeons[i].show(bird.look) else pigeons[i].hide()
        }
        val figures = run.passers?.figures ?: emptyList()
        while (peopleBodies.size < minOf(figures.size, MAX_PEOPLE)) {
            val i = peopleBodies.size
            val paint = peoplePaints.getOrNull(i) ?: paintFor("person")
            fun make(shape: String): List<Dyn> =
                (peopleShapes[shape] ?: emptyList()).map { mesh -> Dyn(entity(mesh, paint)) }
            peopleBodies.add(make("body${i % 8}") to make("far${i % 8}"))
        }
        for ((i, pair) in peopleBodies.withIndex()) {
            val figure = figures.getOrNull(i)
            val away = figure?.let {
                hypot(it.position.x - eye.x, hypot(it.position.y - eye.y, it.position.z - eye.z))
            } ?: Double.MAX_VALUE
            val seen = figure != null && figure.isOut && away < quality.peopleReach
            val far = !quality.peopleFullBody || away > 12.5
            for (dyn in pair.first) { dyn.show(seen && !far); if (seen && !far) dyn.put(personMatrix(figure)) }
            for (dyn in pair.second) { dyn.show(seen && far); if (seen && far) dyn.put(personMatrix(figure)) }
            if (seen) {
                peoplePaints.getOrNull(i)?.setParameter(
                    "pose", figure.stride, minOf(1f, figure.speed / 1.25f), figure.wave, figure.head,
                )
            }
        }
    }

    fun close() {
        setShown(false)
        dove.close()
        for (body in pigeons) body.close()
        for ((full, far) in peopleBodies) for (dyn in full + far) {
            engine.destroyEntity(dyn.entity)
            EntityManager.get().destroy(dyn.entity)
        }
        for (paint in peoplePaints) engine.destroyMaterialInstance(paint)
        for (mesh in meshes) {
            engine.destroyVertexBuffer(mesh.points)
            engine.destroyIndexBuffer(mesh.corners)
        }
        engine.destroyVertexBuffer(mesh0Points)
        engine.destroyIndexBuffer(mesh0Corners)
    }

    private fun personMatrix(f: Figure): FloatArray {
        val c = cos(f.yaw) * f.size
        val s = sin(f.yaw) * f.size
        return floatArrayOf(
            c, 0f, -s, 0f,
            0f, f.size, 0f, 0f,
            s, 0f, c, 0f,
            f.position.x, f.position.y, f.position.z, 1f,
        )
    }

    /** Ry(yaw) * Rx(pitch) * Rz(roll) * scale, column by column, as Birds.place composes it. */
    private fun matrix(look: Birds.Look, mirror: Boolean = false): FloatArray {
        val cy = cos(look.yaw); val sy = sin(look.yaw)
        val cp = cos(look.pitch); val sp = sin(look.pitch)
        val cr = cos(look.roll); val sr = sin(look.roll)
        val size = look.size.toDouble()
        val sx = if (mirror) -size else size // the left wing is the right one mirrored
        return floatArrayOf(
            ((cy * cr + sy * sp * sr) * sx).toFloat(), (cp * sr * sx).toFloat(),
            ((-sy * cr + cy * sp * sr) * sx).toFloat(), 0f,
            ((-cy * sr + sy * sp * cr) * size).toFloat(), (cp * cr * size).toFloat(),
            ((sy * sr + cy * sp * cr) * size).toFloat(), 0f,
            (sy * cp * size).toFloat(), (-sp * size).toFloat(), (cy * cp * size).toFloat(), 0f,
            look.p.x.toFloat(), look.p.y.toFloat(), look.p.z.toFloat(), 1f,
        )
    }

    private companion object {
        const val MAX_PEOPLE = 32 // the iPhone's count, and High's
    }
}
