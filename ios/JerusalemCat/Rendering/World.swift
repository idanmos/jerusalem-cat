import Foundation
import CoreGraphics
import Metal
import RealityKit

/// Everything that stands still: the houses, the street, the trees, the hills, the sky and the sun. One place is open at a time.
@MainActor
final class World {
    /// A place as its files are named: the small city of the map, the free roaming in Nahlaot, or a course by its number in the web game.
    enum Site: Equatable {
        case city, roaming, course(Int)
        var mesh: (String, String) { switch self { case .city: ("Places/city", "mesh"); case .roaming: ("Places/roaming", "mesh"); case .course(let n): ("Places/\(n)", "mesh") } }
        var things: (String, String) { switch self { case .city, .roaming: ("Things", "mesh"); case .course(let n): ("Places/\(n)", "things") } }
        var night: Bool { self == .course(11) }
        /// a place that is not built yet has no shapes
        var ready: Bool { (try? Files.url(mesh.0, mesh.1)) != nil }
        /// the painted map of the ground. The two Nahlaots share one
        var map: String? { switch self { case .city: nil; case .roaming, .course(1): "ground_map"; case .course(let n): "Places/\(n)map" } }
        /// its cloths and signs, or the land of the small city
        var sheet: String? { (try? Files.picture(mesh.0)) != nil ? mesh.0 : nil }   // the joined roaming bakes Places/roaming.jpg; until it exists, no fetch, no problem line
    }

    let root = Entity()
    private var still = Entity()                 // the place that is open
    private var site = Site.roaming
    private let sun = Entity(), sky = Entity()
    private let library: MTLLibrary
    private var materials: [String: any Material] = [:]
    private var problems: [String] = []      // what could not be loaded; the rest goes on without it
    func takeProblems() -> [String] { defer { problems.removeAll() }; return problems }
    private typealias Model = (entity: Entity, material: String, middle: V3, half: V3, far: Bool) // half: of a piece that lies still, nothing for what moves. far: a chunk baked far from the way, culled by distance in look(from:)
    private var models: [Model] = []
    private var lanes: (still: Entity, models: [Model])? // put aside while one looks at the map
    private var culledAt = V3(repeating: 1e6), openedAt = V3(repeating: 1e6)
    // The roaming's clock: a day of 24 minutes (Look.daySeconds), starting in the morning so that the first visit has daylight, and kept while
    // the player is elsewhere, so coming back finds the hour where it was left. It runs only while the roaming
    // is open. `heldHour` is staying in one hour, as the plan suggests offering; `clockHeld` is a pause.
    private(set) var hour: Float = 8.7
    /// the roaming's light now, for the lamp light on the cat and who is out in the street
    var roamingLook: Look { look }
    var roamingHour: Float { heldHour ?? hour }
    private var heldHour: Float?, clockHeld = false
    private let day = Machine.asked("CATDAY").flatMap(Int.init) ?? Look.today // the season of this visit
    private var base = Look()                    // the strengths, and the evening, as the game sets them
    private var clock: Task<Void, Never>?
    /// The light as it is now: the game's strengths, and in the roaming the hour and the season.
    private var look: Look {
        var look = base
        if site == .roaming { look.live = true; look.hour = heldHour ?? hour; look.dayOfYear = day }
        return look
    }

    init(library: MTLLibrary) { self.library = library }

    /// what all places share
    func prepare(_ look: Look) async {
        await makeMaterials(look)
        addSky()
        sun.look(at: .zero, from: Look.toSun, relativeTo: nil)
        root.addChild(sun)
    }

    /// Opens a place. The one before it is let go first, so that the memory never holds two. Only the lanes wait behind the small city of the map.
    func open(_ site: Site, _ look: Look, progress: (Double) -> Void) async throws {
        clock?.cancel(); clock = nil
        clockHeld = false
        culledAt = V3(repeating: 1e6); openedAt = culledAt
        root.removeChild(still)
        lanes = nil
        if site == .city, self.site == .roaming { lanes = (still, models) }
        still = Entity()
        models.removeAll()
        self.site = site
        root.addChild(still)
        await dress(site)
        progress(0.3)
        let (name, kind) = site.mesh
        let pack = try await Task.detached(priority: .userInitiated) { try Pack(Files.data(name, kind)) }.value
        var from = Date()
        for (i, piece) in pack.pieces.enumerated() {
            do { try add(pack, piece) } catch { problems.append("\(piece.name): \(error)") }
            // The screen breathes now and then. Not after every piece: while RealityKit draws, each pause can cost a whole picture, and there are hundreds
            if Date().timeIntervalSince(from) > 0.04 { progress(0.35 + 0.65 * Double(i) / Double(pack.pieces.count)); await Task.yield(); from = Date() }
        }
        if site == .roaming { // small things that their own tools put on the finished street: lamps.py, mast.py
            for name in ["lamps", "mast"] { if let more = try? Pack(Files.data("Places/\(name)", "mesh")) { for piece in more.pieces { try? add(more, piece) } } }
        }
        apply(look)
        if site == .roaming { startClock() } else { clock?.cancel(); clock = nil }
    }

    /// Back from the map: the lanes still stand, and only their pictures and their light are put on again.
    func back(_ look: Look) async {
        guard let lanes else { return }
        self.lanes = nil; culledAt = V3(repeating: 1e6); openedAt = culledAt
        root.removeChild(still)
        (still, models) = lanes; site = .roaming
        root.addChild(still)
        await dress(site)
        apply(look); startClock()
    }

    /// The day turned by hand, on the pause screen: it stays where it was left. `full` also reaches every model that keeps its own light.
    func turn(to new: Float, full: Bool) {
        hour = (new + 24).truncatingRemainder(dividingBy: 24); heldHour = hour
        if site == .roaming { applyLight(full: full) }
    }
    /// Stay in one hour of the roaming, or let the day move again with nil.
    func stay(atHour held: Float?) { heldHour = held; if site == .roaming { applyLight(full: true) } }
    /// Hold the roaming's clock, for a pause, and let it go again.
    func holdClock(_ hold: Bool) { clockHeld = hold }

    private func startClock() {
        clock?.cancel()
        clock = Task { [weak self] in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled else { return }
                let now = Date(), dt = Float(now.timeIntervalSince(last)); last = now
                guard !clockHeld, heldHour == nil else { continue }
                hour = (hour + dt * 24 / Look.daySeconds).truncatingRemainder(dividingBy: 24)
                applyLight()
            }
        }
    }

    func apply(_ look: Look) { base = look; applyLight(full: true) }

    private var felt = SIMD8<Float>(repeating: 9) // what the models were last told
    /// The sun, its shadows and the sky move every time, so they never step. The materials, of which every model holds a copy, are told
    /// only when the hour looks different on them: at noon that is once in many seconds, at sunset twice in one.
    private func applyLight(full: Bool = false) {
        let look = self.look, course = site != .roaming, colour = look.lightColour
        sun.look(at: .zero, from: look.toLight, relativeTo: nil)
        sun.components.set(DirectionalLightComponent(color: .init(red: CGFloat(colour.x), green: CGFloat(colour.y), blue: CGFloat(colour.z), alpha: 1), intensity: look.lux))
        sun.components.set(DirectionalLightComponent.Shadow(maximumDistance: course ? 46 : 24, depthBias: 1))
        if var m = materials["sky"] as? CustomMaterial { m.custom.value = look.forShaders; materials["sky"] = m }
        sky.components[ModelComponent.self]?.materials = [material("sky")] // it lives outside the per-place model list
        let change = simd_abs(look.felt - felt)
        guard full || change.max() > 0.015 else { return }
        felt = look.felt
        // People, animals and glows carry a pose or a colour of their own in the same four numbers, not the hour.
        let own: Set<String> = ["person", "gazelle", "beast", "glow"]
        for (name, material) in materials where !own.contains(name) {
            if var m = material as? CustomMaterial { m.custom.value = look.forShaders; materials[name] = m }
        }
        for m in models where !own.contains(m.material) { m.entity.components[ModelComponent.self]?.materials = [material(m.material)] }
    }

    func material(_ name: String) -> any Material { materials[name] ?? SimpleMaterial(color: .lightGray, isMetallic: false) }

    /// The birds are the same on every course, and stay in memory.
    private var flock: (dove: Shapes, pigeons: Shapes)?
    func birds() throws -> (dove: Shapes, pigeons: Shapes) { if let flock { return flock }; let made = (dove: try Shapes(self, file: "Places/birds", "things"), pigeons: try Shapes(self, file: "Places/pigeons", "things")); flock = made; return made }

    /// Lets something that moves share the light settings.
    func watch(_ entity: Entity, material: String) { models.append((entity, material, .zero, .zero, false)) }

    /// The sky is around the eye, wherever in the city it is. Far leaf, bark and grass
    /// chunks (Mount Scopus and the zoo are mostly trees) sleep beyond 220 m with
    /// hysteresis, so their cost is not paid across the whole place; near chunks and
    /// market details use distance to the nearest point of each cell.
    /// - Parameter eye: Camera position in world metres.
    func look(from eye: V3) {
        sky.position = eye
        guard site != .city else { return }
        if simd_length(eye - openedAt) > 1 { openedAt = eye; letOpen(near: eye) }
        guard simd_length(eye - culledAt) > 10 else { return }
        culledAt = eye
        if site == .roaming {
            for model in models where model.entity.name.contains(".near.shop") {
                let delta = simd_max(simd_abs(eye - model.middle) - model.half, .zero)
                let distance = simd_length_squared(delta)
                if model.entity.isEnabled, distance > 80 * 80 { model.entity.isEnabled = false }
                else if !model.entity.isEnabled, distance < 64 * 64 { model.entity.isEnabled = true }
            }
        }
        for m in models where m.far && ["leaf", "bark", "bark.whole", "grass"].contains(m.material) {
            let away = simd_length(V2(m.middle.x - eye.x, m.middle.z - eye.z))
            if m.entity.isEnabled, away > 240 { m.entity.isEnabled = false }
            else if !m.entity.isEnabled, away < 200 { m.entity.isEnabled = true }
        }
    }

    /// Behind what may open up before the cat the chip works out every dot as well. The eye is never 9 m from the cat (scenario camera), so what is further
    /// from it wears the twin of its material that cannot open. The nearest of a kind always may, so that its program is made with all the others.
    private func letOpen(near eye: V3) {
        for (kind, pieces) in Dictionary(grouping: models.indices.filter { models[$0].half != .zero }, by: { String(models[$0].entity.name.prefix { $0 != "." }) }) where materials[kind + ".whole"] != nil {
            let far = pieces.map { simd_length(simd_max(simd_abs(eye - models[$0].middle) - models[$0].half, .zero)) }, reach = max(9, far.min()!)
            for (i, far) in zip(pieces, far) {
                let now = far <= reach ? kind : kind + ".whole"
                if now != models[i].material { models[i].material = now; models[i].entity.components[ModelComponent.self]?.materials = [material(now)] }
            }
        }
    }

    // MARK: - what things are made of

    private var loaded: [String: CustomMaterial.Texture] = [:]
    /// all of them at once, so that they wait together
    private func fetch(_ names: Set<String>) async {
        let waiting = names.filter { !$0.isEmpty && loaded[$0] == nil }.map { name in (name, Task { try await World.picture(name) }) } // no task group, see Feel
        for (name, task) in waiting {
            do { loaded[name] = CustomMaterial.Texture(try await task.value) } catch { problems.append("\(name): \(error)") }
        }
    }
    private static func picture(_ name: String) async throws -> TextureResource {
        let raw = name.hasSuffix("_n") || name.hasPrefix("ground_") || name.hasSuffix("map") || name == "sky0" || name == "clouds" // numbers, not colours
        return try await TextureResource(contentsOf: Files.picture(name), withName: name, options: .init(semantic: raw ? .raw : .color, mipmapsMode: .allocateAndGenerateAll))
    }

    /// the pictures that belong to one place only
    private func dress(_ site: Site) async {
        // Release material references before starting new texture requests.
        if var ground = materials["ground"] as? CustomMaterial {
            ground.custom.texture = nil
            materials["ground"] = ground
        }
        for name in ["cloth", "sign", "city"] {
            if var m = materials[name] as? CustomMaterial {
                m.baseColor = .init(tint: .white)
                materials[name] = m
            }
        }
        for name in loaded.keys where name.hasPrefix("Places/") { loaded[name] = nil }
        await fetch(Set([site.map, site.sheet].compactMap { $0 }))
        if var ground = materials["ground"] as? CustomMaterial, let name = site.map, let map = loaded[name] { ground.custom.texture = map; materials["ground"] = ground }
        guard let sheet = site.sheet, let picture = loaded[sheet] else { return }
        for name in site == .roaming ? ["sign"] : ["cloth", "sign", "city"] { if var m = materials[name] as? CustomMaterial { m.baseColor = .init(tint: .white, texture: picture); materials[name] = m } } // its washing has colours of its own
    }

    /// Shares the ground light texture with fur and cape to sample market lamps after sunset.
    /// - Parameter look: Lighting for the current scene.
    private func makeMaterials(_ look: Look) async {
        struct Pictures { var base = "", normal = "", roughness = "", metallic = "", emissive = "", shade = "", custom = "" }
        let list: [(name: String, shader: String, pictures: Pictures)] = [
            ("wall", "wallSurface", Pictures(base: "block", normal: "block_n", roughness: "walls", metallic: "walls_n", emissive: "plaster", shade: "plaster_n", custom: "clouds")),
            ("facade", "facadeSurface", Pictures(base: "block", normal: "block_n", roughness: "walls", metallic: "walls_n", emissive: "plaster", shade: "plaster_n", custom: "clouds")),
            ("ashlar", "wallSurface", Pictures(base: "ashlar", normal: "block_n", custom: "clouds")),
            ("roof", "roofSurface", Pictures(base: "roof", normal: "roof_n", custom: "clouds")),
            ("plaster", "roofSurface", Pictures(base: "plaster", normal: "plaster_n", custom: "clouds")),
            ("tiles", "tileSurface", Pictures(base: "rtile", normal: "rtile_n", custom: "clouds")),
            ("wood", "woodSurface", Pictures(base: "wood", normal: "wood_n")),
            ("shopWood", "shopWoodSurface", Pictures(base: "wood", normal: "wood_n")),
            ("bark", "barkSurface", Pictures(base: "dirt", normal: "dirt_n")), ("bark.whole", "barkWhole", Pictures(base: "dirt", normal: "dirt_n")),
            ("prop", "propSurface", Pictures(base: "props")), ("prop.whole", "propWhole", Pictures(base: "props")),
            ("leaf", "leafSurface", Pictures(base: "leaves")),
            ("feather", "featherSurface", Pictures(base: "feathers")),
            ("ground", "groundSurface", Pictures(base: "dirt", normal: "pave_n", roughness: "ground_light", metallic: "pave", emissive: "asph", shade: "clouds")),
            ("hill", "hillSurface", Pictures(custom: "clouds")),
            ("plain", "plainSurface", Pictures()), ("plain.whole", "plainWhole", Pictures()),
            ("metal", "metalSurface", Pictures()), ("metal.whole", "metalWhole", Pictures()),
            ("glass", "glassSurface", Pictures()),
            ("plume", "plumageSurface", Pictures()), ("plume.whole", "plumageWhole", Pictures()),
            ("water", "waterSurface", Pictures(custom: "clouds")),
            ("grass", "grassSurface", Pictures()),
            ("fur", "furSurface", Pictures(roughness: "ground_light")),
            ("sky", "skySurface", Pictures(emissive: "sky0")),
            ("shade", "shadeSurface", Pictures()),
            ("person", "personSurface", Pictures()),
            ("gazelle", "gazelleSurface", Pictures()),
            ("beast", "beastSurface", Pictures()),
            ("cloth", "clothSurface", Pictures()),
            ("cape", "capeSurface", Pictures(roughness: "ground_light")),
            ("sign", "signSurface", Pictures()),
            ("glow", "glowSurface", Pictures()),
            ("city", "citySurface", Pictures()),
        ]
        await fetch(Set(["ground_lamps"] + list.flatMap { [$0.pictures.base, $0.pictures.normal, $0.pictures.roughness, $0.pictures.metallic, $0.pictures.emissive, $0.pictures.shade, $0.pictures.custom] }))
        for (name, shader, pictures) in list {
            let moves = ["leaf": "leafWind", "person": "personLimbs", "gazelle": "gazelleLimbs", "beast": "beastLimbs", "cloth": "clothWind", "grass": "grassWind"][name].map { CustomMaterial.GeometryModifier(named: $0, in: library) }
            var m: CustomMaterial
            do { m = try CustomMaterial(surfaceShader: .init(named: shader, in: library), geometryModifier: moves, lightingModel: ["sky", "shade", "glow", "city"].contains(name) ? .unlit : .lit) }
            catch { problems.append("\(shader): \(error)"); continue }
            if let t = loaded[pictures.base] { m.baseColor = .init(tint: .white, texture: t) }
            if let t = loaded[pictures.normal] { m.normal = .init(texture: t) }
            if let t = loaded[pictures.roughness] { m.roughness = .init(scale: 1, texture: t) }
            if let t = loaded[pictures.metallic] { m.metallic = .init(scale: 1, texture: t) }
            if let t = loaded[pictures.emissive] { m.emissiveColor = .init(color: .white, texture: t) }
            if let t = loaded[pictures.shade] { m.ambientOcclusion = .init(texture: t) } // the slot is free, and the shader reads it as it likes
            if let t = loaded[pictures.custom] { m.custom.texture = t }
            if let t = loaded["ground_lamps"] { m.specular = .init(scale: 0, texture: t) } // not for its shine: where the lamps of the roaming hang and what they light
            m.custom.value = look.forShaders
            if name == "leaf" || name == "feather" || name == "fur" { m.opacityThreshold = 0.42 }
            if name == "leaf" || name == "feather" || name == "sky" || name == "cloth" || name == "cape" || name == "grass" { m.faceCulling = .none }
            if name == "shade" || name == "glow" { m.blending = .transparent(opacity: .init(floatLiteral: 1)); m.writesDepth = false }
            materials[name] = m
        }
    }

    // MARK: - shapes

    /// A point as tools/bake.cpp writes it, 44 bytes. The file goes to the GPU as it is, so opening a place is hardly more than reading it.
    private static let layout: [LowLevelMesh.Attribute] = [
        .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .char4Normalized, offset: 12),
        .init(semantic: .tangent, format: .char4Normalized, offset: 16), .init(semantic: .bitangent, format: .char4Normalized, offset: 20),
        .init(semantic: .uv0, format: .float2, offset: 24), .init(semantic: .color, format: .uchar4Normalized, offset: 32), .init(semantic: .uv1, format: .float2, offset: 36),
    ]

    static func mesh(_ pack: Pack, _ piece: Pack.Piece) throws -> MeshResource {
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = piece.points.count / Pack.point
        d.indexCapacity = piece.indices.count / 4
        d.indexType = .uint32
        d.vertexAttributes = layout
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: Pack.point)]
        let mesh = try LowLevelMesh(descriptor: d)
        pack.data.withUnsafeBytes { all in
            mesh.withUnsafeMutableBytes(bufferIndex: 0) { $0.copyMemory(from: UnsafeRawBufferPointer(rebasing: all[piece.points])) }
            mesh.withUnsafeMutableIndices { $0.copyMemory(from: UnsafeRawBufferPointer(rebasing: all[piece.indices])) }
        }
        let part = LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle, bounds: BoundingBox(min: piece.low, max: piece.high))
        mesh.parts.replaceAll([part])
        return try MeshResource(from: mesh)
    }

    /// Use the foreground cutout only on wooden market details.
    /// - Parameters:
    ///   - pack: Loaded world geometry.
    ///   - piece: Mesh group with its original export name.
    /// - Throws: A mesh construction error.
    private func add(_ pack: Pack, _ piece: Pack.Piece) throws {
        let key = piece.name.hasPrefix("wood.near.shop") ? "shopWood" : piece.material
        let entity = Entity()
        entity.name = piece.name
        entity.components.set(ModelComponent(mesh: try World.mesh(pack, piece), materials: [material(key)]))
        entity.components.set(DynamicLightShadowComponent(castsShadow: piece.close && !["ground", "grass", "water"].contains(piece.material)))
        still.addChild(entity)
        models.append((entity, key, (piece.low + piece.high) / 2, (piece.high - piece.low) / 2, !piece.close))
    }

    private func addSky() {
        sky.components.set(ModelComponent(mesh: .generateSphere(radius: 11000), materials: [material("sky")]))
        sky.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(sky)
    }
}

/// The file that tools/bake.cpp writes: a list of meshes, then all of their points, then all of their indices.
struct Pack: Sendable {
    struct Piece: Sendable {
        let name: String, points, indices: Range<Int>, low, high: V3    // where they lie in the file, in bytes
        var material: String { String(name.prefix { $0 != "." }) }
        var close: Bool { name.contains(".near.") }
    }
    static let point = 44
    let data: Data, pieces: [Piece]

    enum Wrong: Error { case file }

    init(_ data: Data) throws {
        guard data.count > 8, data.prefix(4).elementsEqual("CAT1".utf8) else { throw Wrong.file }
        self.data = data
        pieces = try data.withUnsafeBytes { raw in
            func u32(_ at: Int) -> Int { Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }
            func v3(_ at: Int) -> V3 { V3(raw.loadUnaligned(fromByteOffset: at, as: Float.self), raw.loadUnaligned(fromByteOffset: at + 4, as: Float.self), raw.loadUnaligned(fromByteOffset: at + 8, as: Float.self)) }
            let count = u32(4)
            // Do not trust the header before any unsafe reads or allocation.
            guard count <= (raw.count - 8) / 64 else { throw Wrong.file }
            let points = 8 + count * 64
            let heads = (0..<count).map { 8 + $0 * 64 }
            let pointCapacity = (raw.count - points) / Pack.point
            var pointCount = 0
            for h in heads {
                let n = u32(h + 28)
                guard n <= pointCapacity - pointCount else { throw Wrong.file }
                pointCount += n
            }
            let indices = points + pointCount * Pack.point
            let indexCapacity = (raw.count - indices) / 4
            return try heads.map { h in
                let p0 = u32(h + 24), pn = u32(h + 28)
                let i0 = u32(h + 32), n = u32(h + 36)
                guard p0 <= pointCount, pn <= pointCount - p0,
                      i0 <= indexCapacity, n <= indexCapacity - i0,
                      n % 3 == 0 else { throw Wrong.file }
                let low = v3(h + 40), high = v3(h + 52)
                guard (0..<3).allSatisfy({ low[$0].isFinite && high[$0].isFinite && low[$0] <= high[$0] }) else { throw Wrong.file }
                let p = points + p0 * Pack.point, i = indices + i0 * 4
                return Piece(name: String(decoding: raw[h..<h + 24].prefix { $0 != 0 }, as: UTF8.self), points: p..<p + pn * Pack.point, indices: i..<i + n * 4, low: low, high: high)
            }
        }
    }
}

enum Files {
    enum Missing: Error { case file(String) }
    static func url(_ name: String, _ kind: String) throws -> URL {
        let path = name.split(separator: "/").map(String.init), folder = ([kind == "wav" || kind == "mp3" ? "Sound" : "Data"] + path.dropLast()).joined(separator: "/")
        guard let url = Bundle.main.url(forResource: path.last, withExtension: kind, subdirectory: folder) else { throw Missing.file(name + "." + kind) }
        return url
    }
    /// The shapes of a place are kept packed.
    static func data(_ name: String, _ kind: String) throws -> Data {
        let data = try Data(contentsOf: url(name, kind), options: .mappedIfSafe)
        return name.hasPrefix("Places/") ? try (data as NSData).decompressed(using: .zlib) as Data : data
    }
    static func picture(_ name: String) throws -> URL { try (try? url(name, "jpg")) ?? url(name, "png") }
}
