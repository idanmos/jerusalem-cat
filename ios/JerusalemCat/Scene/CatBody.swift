import Foundation
import Metal
import RealityKit

/// The cat that is seen: its skin, and layer upon layer of fur. Fur.metal moves all of it on the GPU, straight into the meshes.
@MainActor
final class CatBody {
    static let layers = 28

    let root = Entity()
    private struct Part { let mesh: LowLevelMesh, source: MTLBuffer, points: Int, copies: Int, first: Int }
    private struct Setup { var points, first, layers: UInt32; var time: Float; var body: float4x4 } // as FurSetup in Fur.metal
    private let queue: MTLCommandQueue
    private let grow: MTLComputePipelineState
    private var parts: [Part] = []
    private let shade = Entity()

    init(device: MTLDevice, library: MTLLibrary, world: World) throws {
        guard let queue = device.makeCommandQueue(), let function = library.makeFunction(name: "growFur") else { throw Files.Missing.file("growFur") }
        self.queue = queue
        grow = try device.makeComputePipelineState(function: function)

        let data = try Files.data("cat", "body")
        try data.withUnsafeBytes { raw in
            func u32(_ at: Int) -> Int { Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }
            var at = 20
            for i in 0..<2 {
                let points = u32(4 + i * 8), count = u32(8 + i * 8), copies = i == 0 ? 1 : CatBody.layers
                guard let source = device.makeBuffer(bytes: raw.baseAddress! + at, length: points * 32) else { throw Files.Missing.file("cat.body") }
                let start = at + points * 32
                let mesh = try CatBody.mesh(points: points * copies, indices: count * copies)
                mesh.withUnsafeMutableIndices { to in
                    let to = to.bindMemory(to: UInt32.self)
                    for c in 0..<copies { for k in 0..<count { to[c * count + k] = UInt32(c * points) + raw.loadUnaligned(fromByteOffset: start + k * 4, as: UInt32.self) } }
                }
                parts.append(Part(mesh: mesh, source: source, points: points, copies: copies, first: i))
                at = start + count * 4
            }
        }
        for (i, part) in parts.enumerated() {
            let e = Entity()
            e.components.set(ModelComponent(mesh: try MeshResource(from: part.mesh), materials: [world.material("fur")]))
            e.components.set(DynamicLightShadowComponent(castsShadow: i == 0)) // the skin throws the shadow
            world.watch(e, material: "fur")
            root.addChild(e)
        }
        shade.components.set(ModelComponent(mesh: .generatePlane(width: 0.6, depth: 0.6), materials: [world.material("shade")]))
        shade.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(shade)
    }

    func show(_ pose: CatPose, _ cat: Walker, time: Float) {
        let floor = cat.place.floor([cat.position.x, cat.position.z], below: cat.position.y + 0.1), high = cat.position.y - floor
        shade.position = [cat.position.x, floor + 0.008, cat.position.z]
        shade.orientation = simd_quatf(angle: cat.yaw, axis: [0, 1, 0])
        shade.scale = V3(repeating: max(0.01, 1 - high * 1.6))
        shade.isEnabled = high < 0.6

        guard let commands = queue.makeCommandBuffer(), let encoder = commands.makeComputeCommandEncoder() else { return }
        encoder.setComputePipelineState(grow)
        encoder.setBytes(pose.skin, length: pose.skin.count * MemoryLayout<float4x4>.stride, index: 1)
        for part in parts {
            var set = Setup(points: UInt32(part.points), first: UInt32(part.first), layers: UInt32(CatBody.layers), time: time, body: pose.body)
            encoder.setBuffer(part.source, offset: 0, index: 0)
            encoder.setBytes(&set, length: MemoryLayout<Setup>.stride, index: 2)
            encoder.setBuffer(part.mesh.replace(bufferIndex: 0, using: commands), offset: 0, index: 3)
            let group = grow.threadExecutionWidth // whole groups only, growFur skips what is over: not every simulator can do uneven ones
            encoder.dispatchThreadgroups(MTLSize(width: (part.points * part.copies + group - 1) / group, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: group, height: 1, depth: 1))
        }
        encoder.endEncoding()
        commands.commit()
    }

    private static func mesh(points: Int, indices: Int) throws -> LowLevelMesh {
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = points
        d.indexCapacity = indices
        d.indexType = .uint32
        d.vertexAttributes = [ // as FurPoint in Fur.metal
            .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24), .init(semantic: .uv1, format: .float2, offset: 32), .init(semantic: .color, format: .float4, offset: 48),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: 64)]
        let mesh = try LowLevelMesh(descriptor: d)
        // the points are in the world itself, so the box is as large as the place
        mesh.parts.replaceAll([.init(indexCount: indices, topology: .triangle, bounds: BoundingBox(min: [-60, -30, -60], max: [60, 50, 60]))])
        return mesh
    }
}
