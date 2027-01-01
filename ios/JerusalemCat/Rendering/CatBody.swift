import Foundation
import Metal
import QuartzCore
import RealityKit

/// Moves the skin and the fur of all the cats on the GPU, straight into their meshes. Fur.metal does the work.
@MainActor
final class CatFur {
    /// One of the parts in cat.body: the hero's skin and fur, then a light body and its eyes for each of the other coats.
    struct Part {
        let source: MTLBuffer, points: Int, indices: [UInt32]
        /// without the triangles that no hair grows from: nose, pads, lips. What Fur.metal and furSurface leave out is not even drawn
        var furry: [UInt32] {
            let coat = source.contents().assumingMemoryBound(to: UInt8.self)
            func bare(_ i: UInt32) -> Bool { coat[Int(i) * 32 + 19] < 15 } // 0.06 of 255, as in furSurface
            return stride(from: 0, to: indices.count, by: 3).filter { !(bare(indices[$0]) && bare(indices[$0 + 1]) && bare(indices[$0 + 2])) }.flatMap { indices[$0..<$0 + 3] }
        }
    }
    fileprivate struct Setup { var points, first, layers, copies: UInt32; var time, lid: Float; var hero: UInt32; var body: float4x4 } // as FurSetup in Fur.metal
    let parts: [Part]
    private let queue: MTLCommandQueue
    private let grow: MTLComputePipelineState
    let took: Double                                     // to make that program, in seconds

    init(device: MTLDevice, library: MTLLibrary) throws {
        guard let queue = device.makeCommandQueue(), let function = library.makeFunction(name: "growFur") else { throw Files.Missing.file("growFur") }
        self.queue = queue
        let began = CACurrentMediaTime()
        grow = try device.makeComputePipelineState(function: function)
        took = CACurrentMediaTime() - began
        parts = try Files.data("cat", "body").withUnsafeBytes { raw in
            func u32(_ at: Int) -> Int { Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }
            guard raw.count >= 8, raw.prefix(4).elementsEqual("BODY".utf8) else { throw Files.Missing.file("cat.body header") }
            let count = u32(4)
            guard count >= 2, count <= (raw.count - 8) / 8 else { throw Files.Missing.file("cat.body parts") }
            var at = 8 + count * 8
            return try (0..<count).map { i in
                let points = u32(8 + i * 8), n = u32(12 + i * 8), start = at + points * 32
                guard points > 0, start <= raw.count, n > 0, n % 3 == 0, n <= (raw.count - start) / 4 else { throw Files.Missing.file("cat.body ranges") }
                for vertex in stride(from: at, to: start, by: 32) {
                    for bone in 20..<24 where raw[vertex + bone] >= 28 { throw Files.Missing.file("cat.body bone") }
                }
                let indices = (0..<n).map { raw.loadUnaligned(fromByteOffset: start + $0 * 4, as: UInt32.self) }
                guard indices.allSatisfy({ Int($0) < points }), let base = raw.baseAddress,
                      let source = device.makeBuffer(bytes: base + at, length: points * 32) else { throw Files.Missing.file("cat.body") }
                at = start + n * 4
                return Part(source: source, points: points, indices: indices)
            }
        }
    }

    /// `eye`: from where they are seen, and which way it looks. The fur is as thick as can be told apart from there, and who is behind it rests
    func draw(_ cats: [(body: CatBody, pose: CatPose)], time: Float, eye: (at: V3, ahead: V3)? = nil) {
        guard !cats.isEmpty, let commands = queue.makeCommandBuffer(), let encoder = commands.makeComputeCommandEncoder() else { return }
        encoder.setComputePipelineState(grow)
        let group = grow.threadExecutionWidth // whole groups only, growFur skips what is over: not every simulator can do uneven ones
        for (body, pose) in cats {
            if let eye {
                let way = V3(pose.body.columns.3.x, pose.body.columns.3.y, pose.body.columns.3.z) - eye.at
                body.seen = simd_dot(way, eye.ahead) > -3
                guard body.seen else { continue }
                body.fit(away: simd_length(way))
            }
            encoder.setBytes(pose.skin, length: pose.skin.count * MemoryLayout<float4x4>.stride, index: 1)
            for coat in body.coats {
                var set = Setup(points: UInt32(coat.part.points), first: UInt32(coat.first), layers: UInt32(body.grown), copies: UInt32(coat.copies), time: time, lid: pose.lid, hero: body.wearsCape ? 1 : 0, body: pose.body)
                encoder.setBuffer(coat.part.source, offset: 0, index: 0)
                encoder.setBytes(&set, length: MemoryLayout<Setup>.stride, index: 2)
                encoder.setBuffer(coat.mesh.replace(bufferIndex: 0, using: commands), offset: 0, index: 3)
                encoder.dispatchThreadgroups(MTLSize(width: (coat.part.points * coat.copies + group - 1) / group, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: group, height: 1, depth: 1))
            }
        }
        encoder.endEncoding()
        commands.commit()
    }
}

/// One cat that is seen: its skin, layer upon layer of fur, and the shade under its belly.
@MainActor
final class CatBody {
    enum Look { case hero, other(coat: Int) } // coats 1 to 4

    let root = Entity()
    let layers: Int
    fileprivate private(set) var grown: Int // the layers that are there now
    fileprivate var seen = true { didSet { if seen != oldValue { for coat in coats { coat.entity.isEnabled = seen } } } }
    fileprivate struct Coat { let entity: Entity, mesh: LowLevelMesh, part: CatFur.Part; let first, copies: Int }
    fileprivate private(set) var coats: [Coat] = []
    private let shade = Entity()
    /// Only the roaming hero needs individual contact shadows.
    private var contacts: [Entity] = []
    /// Only the playable cat uses the ginger tabby shader pattern.
    fileprivate var wearsCape: Bool { cape != nil }
    private var cape: (mesh: LowLevelMesh, entity: Entity)?

    /// `far`: on a course the cat is a tenth of the screen, and half of the layers look the same
    init(_ look: Look, fur: CatFur, world: World, far: Bool = false) throws {
        switch look {
        case .hero:
            layers = far ? 15 : 28; grown = layers
            try add(fur.parts[0], first: 0, copies: 1, shadow: true, world)
            try add(fur.parts[1], first: 1, copies: layers, shadow: false, world)
            try addCape(world)
        case .other(let coat):
            guard coat >= 0, coat < fur.parts.count / 2 else { throw Files.Missing.file("cat.body coat") }
            layers = far ? 7 : 12; grown = layers
            try add(fur.parts[2 * coat], first: 0, copies: 1, shadow: true, world)
            try add(fur.parts[2 * coat], first: 1, copies: layers, shadow: false, world)
            try add(fur.parts[2 * coat + 1], first: 0, copies: 1, shadow: false, world)
        }
        shade.components.set(ModelComponent(mesh: .generatePlane(width: 0.6, depth: 0.6), materials: [world.material("shade")]))
        shade.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(shade)
        if case .hero = look, !far {
            for _ in 0..<4 {
                let contact = shade.clone(recursive: false)
                contact.isEnabled = false
                contacts.append(contact)
                root.addChild(contact)
            }
        }
    }

    /// Fewer layers of fur from further off, a few at a time. Fur.metal folds up the rest: the parts of a mesh must not change while RealityKit draws it, that brings the app down
    fileprivate func fit(away: Float) {
        let full = Float(layers), want = Int(clamp(full * (layers > 20 ? 1.9 : 3) / away, full * (layers > 20 ? 0.45 : 0.25), full).rounded(.up))
        if abs(want - grown) >= (layers > 20 ? 3 : 2) || want == layers { grown = want }
    }

    /// Puts the shade where the cat is. The body itself is moved by CatFur.draw
    func place(_ cat: some Mover, size: Float = 1) {
        let floor = cat.floor([cat.position.x, cat.position.z], below: cat.position.y + 0.1), high = cat.position.y - floor
        shade.position = V3(cat.position.x, floor + 0.008, cat.position.z) * cat.size
        shade.orientation = simd_quatf(angle: cat.yaw, axis: [0, 1, 0])
        shade.scale = V3(repeating: max(0.01, 1 - high * 1.6) * size * cat.size)
        shade.isEnabled = high < 0.6 && abs(cat.swing) < 0.05
    }

    /// Anchor each soft contact to the surface under that paw, shrinking it as the foot lifts.
    /// - Parameters:
    ///   - cat: Player in the roaming world.
    ///   - pose: Final bone transforms for this frame.
    func placeContacts(_ cat: Walker, pose: CatPose) {
        for (index, contact) in contacts.enumerated() {
            guard cat.state == .ground, let sole = pose.sole(at: index) else {
                contact.isEnabled = false
                continue
            }
            let floor = cat.floor([sole.x, sole.z], below: sole.y + 0.025)
            let weight = 1 - smooth(0.005, 0.065, abs(sole.y - floor))
            contact.isEnabled = weight > 0.05
            if contact.isEnabled {
                contact.position = [sole.x, floor + 0.004, sole.z]
                contact.orientation = shade.orientation
                contact.scale = V3(0.335, 1, 0.235) * weight
            }
        }
    }

    /// The cape is a small cloth, so its points are written here and not on the GPU
    func wear(_ cloth: Cape) {
        guard let cape else { return }
        cape.entity.isEnabled = !cloth.points.isEmpty
        guard cape.entity.isEnabled else { return }
        cape.mesh.replaceUnsafeMutableBytes(bufferIndex: 0) { to in
            let to = to.bindMemory(to: CapePoint.self)
            for (i, p) in cloth.points.enumerated() { to[i] = CapePoint(place: (p.place.x, p.place.y, p.place.z), normal: (p.normal.x, p.normal.y, p.normal.z), uv: (p.uv.x, p.uv.y)) }
        }
    }
    private struct CapePoint { var place, normal: (Float, Float, Float); var uv: (Float, Float) } // 32 bytes
    private func addCape(_ world: World) throws {
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = (Cape.across + 1) * (Cape.along + 1)
        d.indexCapacity = Cape.indices.count
        d.indexType = .uint32
        d.vertexAttributes = [.init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12), .init(semantic: .uv0, format: .float2, offset: 24)]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: 32)]
        let mesh = try LowLevelMesh(descriptor: d)
        mesh.withUnsafeMutableIndices { to in Cape.indices.withUnsafeBytes { to.copyMemory(from: $0) } }
        let piece = LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle, bounds: CatBody.everywhere)
        mesh.parts.replaceAll([piece])
        let e = Entity()
        e.components.set(ModelComponent(mesh: try MeshResource(from: mesh), materials: [world.material("cape")]))
        e.components.set(DynamicLightShadowComponent(castsShadow: true))
        e.isEnabled = false
        world.watch(e, material: "cape")
        root.addChild(e)
        cape = (mesh, e)
    }
    // the points are in the world itself, so the box is as large as the city
    private static let everywhere = BoundingBox(min: [-7000, -500, -7000], max: [7000, 500, 7000])

    private func add(_ part: CatFur.Part, first: Int, copies: Int, shadow: Bool, _ world: World) throws {
        let indices = first > 0 ? part.furry : part.indices
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = part.points * copies
        d.indexCapacity = indices.count * copies
        d.indexType = .uint32
        d.vertexAttributes = [ // as FurPoint in Fur.metal
            .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24), .init(semantic: .uv1, format: .float2, offset: 32), .init(semantic: .color, format: .float4, offset: 48),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: 64)]
        let mesh = try LowLevelMesh(descriptor: d)
        mesh.withUnsafeMutableIndices { to in
            let to = to.bindMemory(to: UInt32.self), n = indices.count
            for c in 0..<copies { for k in 0..<n { to[c * n + k] = UInt32((copies - 1 - c) * part.points) + indices[k] } } // the outermost first: what lies under it need not be lit
        }
        let piece = LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle, bounds: CatBody.everywhere)
        mesh.parts.replaceAll([piece])
        let e = Entity()
        e.components.set(ModelComponent(mesh: try MeshResource(from: mesh), materials: [world.material("fur")]))
        e.components.set(DynamicLightShadowComponent(castsShadow: shadow))
        world.watch(e, material: "fur")
        root.addChild(e)
        coats.append(Coat(entity: e, mesh: mesh, part: part, first: first, copies: copies))
    }
}
