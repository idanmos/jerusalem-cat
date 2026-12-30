import Foundation
import CoreGraphics
import Metal
import RealityKit
import UIKit

/// Everything that stands still: the houses, the street, the trees, the hills, the sky and the sun. One place is open at a time.
@MainActor
final class World {
    /// A place as its files are named: the small city of the map, the free roaming in Nahlaot, or a course by its number in the web game.
    enum Site: Equatable {
        case city, roaming, course(Int)
        var mesh: (String, String) { switch self { case .city: ("Places/city", "mesh"); case .roaming: ("Nahlaot", "mesh"); case .course(let n): ("Places/\(n)", "mesh") } }
        var things: (String, String) { switch self { case .city, .roaming: ("Things", "mesh"); case .course(let n): ("Places/\(n)", "things") } }
        /// a place that is not built yet has no shapes
        var ready: Bool { (try? Files.url(mesh.0, mesh.1)) != nil }
        /// the painted map of the ground. The two Nahlaots share one
        var map: String? { switch self { case .city: nil; case .roaming, .course(1): "ground_map"; case .course(let n): "Places/\(n)map" } }
        /// its cloths and signs, or the land of the small city
        var sheet: String? { self == .roaming ? nil : mesh.0 }
    }

    let root = Entity()
    private var still = Entity()                 // the place that is open
    private var site = Site.roaming
    private let sun = Entity(), sky = Entity()
    private let library: MTLLibrary
    private var materials: [String: any Material] = [:]
    private var problems: [String] = []      // what could not be loaded; the rest goes on without it
    func takeProblems() -> [String] { defer { problems.removeAll() }; return problems }
    private var models: [(entity: Entity, material: String)] = []

    init(library: MTLLibrary) { self.library = library }

    /// what all places share
    func prepare(_ look: Look) async {
        await makeMaterials(look)
        addSky()
        sun.look(at: .zero, from: Look.toSun, relativeTo: nil)
        root.addChild(sun)
    }

    /// Opens a place. The one before it is let go first, so that the memory never holds two.
    func open(_ site: Site, _ look: Look) async throws {
        root.removeChild(still)
        still = Entity()
        models.removeAll()
        self.site = site
        root.addChild(still)
        await dress(site)
        let (name, kind) = site.mesh
        let data = try await Task.detached(priority: .userInitiated) { try Files.data(name, kind) }.value
        for k in 0..<(try Piece.count(data)) { // one after the other: a mesh is large, and is there twice until it is handed over
            let piece = await Task.detached(priority: .userInitiated) { Piece(data, k) }.value
            do { try add(piece) } catch { problems.append("\(piece.name): \(error)") }
        }
        apply(look)
    }

    func apply(_ look: Look) {
        let course = site != .roaming
        sun.components.set(DirectionalLightComponent(color: UIColor(red: 1, green: 0.81, blue: 0.61, alpha: 1), intensity: look.lux))
        sun.components.set(DirectionalLightComponent.Shadow(maximumDistance: course ? 64 : 24, depthBias: 1))
        var values = look.forShaders
        values.w = course ? 1 : 0
        for (name, material) in materials { if var m = material as? CustomMaterial { m.custom.value = values; materials[name] = m } }
        for m in models { m.entity.components[ModelComponent.self]?.materials = [material(m.material)] }
    }

    func material(_ name: String) -> any Material { materials[name] ?? SimpleMaterial(color: .lightGray, isMetallic: false) }

    /// Lets something that moves share the light settings.
    func watch(_ entity: Entity, material: String) { models.append((entity, material)) }

    /// The sky is around the eye, wherever in the city it is.
    func look(from eye: V3) { sky.position = eye }

    // MARK: - what things are made of

    private var loaded: [String: CustomMaterial.Texture] = [:]
    private func texture(_ name: String) async -> CustomMaterial.Texture? {
        if name.isEmpty { return nil }
        if let t = loaded[name] { return t }
        let raw = name.hasSuffix("_n") || name.hasPrefix("ground_") || name.hasSuffix("map") || name == "sky0" // numbers, not colours
        do { loaded[name] = CustomMaterial.Texture(try await TextureResource(contentsOf: Files.picture(name), withName: name, options: .init(semantic: raw ? .raw : .color, mipmapsMode: .allocateAndGenerateAll))) }
        catch { problems.append("\(name): \(error)") }
        return loaded[name]
    }

    /// the pictures that belong to one place only
    private func dress(_ site: Site) async {
        for name in loaded.keys where name.hasPrefix("Places/") { loaded[name] = nil }
        if var ground = materials["ground"] as? CustomMaterial, let name = site.map, let map = await texture(name) { ground.custom.texture = map; materials["ground"] = ground }
        guard let sheet = site.sheet, let picture = await texture(sheet) else { return }
        for name in ["cloth", "sign", "city"] { if var m = materials[name] as? CustomMaterial { m.baseColor = .init(tint: .white, texture: picture); materials[name] = m } }
    }

    private func makeMaterials(_ look: Look) async {
        struct Pictures { var base = "", normal = "", roughness = "", metallic = "", emissive = "", custom = "" }
        let list: [(name: String, shader: String, pictures: Pictures)] = [
            ("wall", "wallSurface", Pictures(base: "block", normal: "block_n")),
            ("facade", "facadeSurface", Pictures(base: "block", normal: "block_n")),
            ("ashlar", "wallSurface", Pictures(base: "ashlar", normal: "block_n")),
            ("roof", "roofSurface", Pictures(base: "roof", normal: "roof_n")),
            ("plaster", "roofSurface", Pictures(base: "plaster", normal: "plaster_n")),
            ("tiles", "tileSurface", Pictures(base: "rtile", normal: "rtile_n")),
            ("wood", "woodSurface", Pictures(base: "wood", normal: "wood_n")),
            ("bark", "barkSurface", Pictures(base: "dirt", normal: "dirt_n")),
            ("prop", "propSurface", Pictures(base: "props")),
            ("leaf", "leafSurface", Pictures(base: "leaves")),
            ("ground", "groundSurface", Pictures(base: "dirt", normal: "pave_n", roughness: "ground_light", metallic: "pave", emissive: "asph")),
            ("hill", "hillSurface", Pictures()),
            ("plain", "plainSurface", Pictures()),
            ("metal", "metalSurface", Pictures()),
            ("glass", "glassSurface", Pictures()),
            ("fur", "furSurface", Pictures()),
            ("sky", "skySurface", Pictures(emissive: "sky0")),
            ("shade", "shadeSurface", Pictures()),
            ("person", "personSurface", Pictures()),
            ("cloth", "clothSurface", Pictures()),
            ("cape", "capeSurface", Pictures()),
            ("sign", "signSurface", Pictures()),
            ("glow", "glowSurface", Pictures()),
            ("city", "citySurface", Pictures()),
        ]
        for (name, shader, pictures) in list {
            let moves = ["leaf": "leafWind", "person": "personLimbs", "cloth": "clothWind"][name].map { CustomMaterial.GeometryModifier(named: $0, in: library) }
            var m: CustomMaterial
            do { m = try CustomMaterial(surfaceShader: .init(named: shader, in: library), geometryModifier: moves, lightingModel: ["sky", "shade", "glow", "city"].contains(name) ? .unlit : .lit) }
            catch { problems.append("\(shader): \(error)"); continue }
            if let t = await texture(pictures.base) { m.baseColor = .init(tint: .white, texture: t) }
            if let t = await texture(pictures.normal) { m.normal = .init(texture: t) }
            if let t = await texture(pictures.roughness) { m.roughness = .init(scale: 1, texture: t) }
            if let t = await texture(pictures.metallic) { m.metallic = .init(scale: 1, texture: t) }
            if let t = await texture(pictures.emissive) { m.emissiveColor = .init(color: .white, texture: t) }
            if let t = await texture(pictures.custom) { m.custom.texture = t }
            m.custom.value = look.forShaders
            if name == "leaf" || name == "fur" { m.opacityThreshold = 0.42 }
            if name == "leaf" || name == "sky" || name == "cloth" || name == "cape" { m.faceCulling = .none }
            if name == "sky" { m.writesDepth = false }
            if name == "shade" || name == "glow" { m.blending = .transparent(opacity: .init(floatLiteral: 1)); m.writesDepth = false }
            materials[name] = m
        }
    }

    // MARK: - shapes

    static func mesh(_ piece: Piece) throws -> MeshResource {
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = piece.points.count
        d.indexCapacity = piece.indices.count
        d.indexType = .uint32
        d.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .tangent, format: .float3, offset: 24), .init(semantic: .bitangent, format: .float3, offset: 36),
            .init(semantic: .uv0, format: .float2, offset: 48), .init(semantic: .uv1, format: .float2, offset: 56), .init(semantic: .color, format: .float4, offset: 64),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<Piece.Point>.stride)]
        let mesh = try LowLevelMesh(descriptor: d)
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { to in piece.points.withUnsafeBytes { to.copyMemory(from: $0) } }
        mesh.withUnsafeMutableIndices { to in piece.indices.withUnsafeBytes { to.copyMemory(from: $0) } }
        mesh.parts.replaceAll([.init(indexCount: piece.indices.count, topology: .triangle, bounds: BoundingBox(min: piece.low, max: piece.high))])
        return try MeshResource(from: mesh)
    }

    private func add(_ piece: Piece) throws {
        let entity = Entity()
        entity.name = piece.name
        entity.components.set(ModelComponent(mesh: try World.mesh(piece), materials: [material(piece.material)]))
        entity.components.set(DynamicLightShadowComponent(castsShadow: piece.close && piece.material != "ground"))
        still.addChild(entity)
        models.append((entity, piece.material))
    }

    private func addSky() {
        sky.components.set(ModelComponent(mesh: .generateSphere(radius: 7000), materials: [material("sky")]))
        sky.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(sky)
    }
}

/// One mesh of the file that tools/bake.cpp writes.
struct Piece: Sendable {
    struct Point { // 80 bytes, as the attributes in World.add say
        var place, normal, tangent, bitangent: (Float, Float, Float)
        var uv0, uv1: (Float, Float)
        var color: (Float, Float, Float, Float)
    }
    let name: String
    let points: [Point]
    let indices: [UInt32]
    let low, high: V3
    var material: String { String(name.prefix { $0 != "." }) }
    var close: Bool { name.contains(".near.") }

    enum Wrong: Error { case file }

    static func count(_ data: Data) throws -> Int {
        guard data.count > 8, data.prefix(4).elementsEqual("CAT1".utf8) else { throw Wrong.file }
        return data.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset: 4, as: UInt32.self)) }
    }
    static func read(_ data: Data) throws -> [Piece] { try (0..<count(data)).map { Piece(data, $0) } }

    /// The piece number `k` of a file.
    init(_ data: Data, _ k: Int) {
        self = data.withUnsafeBytes { raw in
            func u32(_ at: Int) -> Int { Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }
            func f32(_ at: Int) -> Float { raw.loadUnaligned(fromByteOffset: at, as: Float.self) }
            func unit(_ at: Int) -> Float { Float(raw.loadUnaligned(fromByteOffset: at, as: Int8.self)) / 127 }
            func part(_ at: Int) -> Float { Float(raw[at]) / 255 }
            let count = u32(4), head = 64, first = 8 + count * head, h = 8 + k * head
            let all = (0..<count).reduce(0) { $0 + u32(8 + $1 * head + 28) }
            let name = String(decoding: raw[h..<h + 24].prefix { $0 != 0 }, as: UTF8.self)
            let points = [Point](unsafeUninitializedCapacity: u32(h + 28)) { to, n in
                n = u32(h + 28)
                for i in 0..<n {
                    let p = first + (u32(h + 24) + i) * 40
                    let a = V3(unit(p + 12), unit(p + 13), unit(p + 14)), t = V3(unit(p + 16), unit(p + 17), unit(p + 18)), b = simd_cross(a, t) * unit(p + 15)
                    (to.baseAddress! + i).initialize(to: Point(place: (f32(p), f32(p + 4), f32(p + 8)), normal: (a.x, a.y, a.z), tangent: (t.x, t.y, t.z), bitangent: (b.x, b.y, b.z),
                                                              uv0: (f32(p + 20), f32(p + 24)), uv1: (f32(p + 32), f32(p + 36)), color: (part(p + 28), part(p + 29), part(p + 30), part(p + 31))))
                }
            }
            let start = first + all * 40 + u32(h + 32) * 4
            let indices = [UInt32](unsafeUninitializedCapacity: u32(h + 36)) { to, n in
                n = u32(h + 36)
                for i in 0..<n { to[i] = raw.loadUnaligned(fromByteOffset: start + i * 4, as: UInt32.self) }
            }
            return Piece(name: name, points: points, indices: indices, low: [f32(h + 40), f32(h + 44), f32(h + 48)], high: [f32(h + 52), f32(h + 56), f32(h + 60)])
        }
    }
    private init(name: String, points: [Point], indices: [UInt32], low: V3, high: V3) { (self.name, self.points, self.indices, self.low, self.high) = (name, points, indices, low, high) }
}

enum Files {
    enum Missing: Error { case file(String) }
    static func url(_ name: String, _ kind: String) throws -> URL {
        let path = name.split(separator: "/").map(String.init), folder = ([kind == "wav" || kind == "mp3" ? "Sound" : "Data"] + path.dropLast()).joined(separator: "/")
        guard let url = Bundle.main.url(forResource: path.last, withExtension: kind, subdirectory: folder) else { throw Missing.file(name + "." + kind) }
        return url
    }
    /// The shapes of a course are kept packed.
    static func data(_ name: String, _ kind: String) throws -> Data {
        let data = try Data(contentsOf: url(name, kind), options: .mappedIfSafe)
        return name.hasPrefix("Places/") ? try (data as NSData).decompressed(using: .zlib) as Data : data
    }
    static func picture(_ name: String) throws -> URL { try (try? url(name, "jpg")) ?? url(name, "png") }
}
