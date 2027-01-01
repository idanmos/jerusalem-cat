import Foundation
@_exported import simd
import Metal
import CoreGraphics
import SwiftUI
public protocol Component {}
public protocol Material {}
public protocol Resource {}
public struct BoundingBox { public init(min: SIMD3<Float>, max: SIMD3<Float>) {} }
@MainActor @preconcurrency open class Entity { public var isActive: Bool { true }; public var scene: RealityKit.Scene? { nil }; public var transform = Transform(); public init() {}; public var name = ""; public var children: [Entity] = []; public var isEnabled = true; public var position = SIMD3<Float>.zero, scale = SIMD3<Float>.one; public var orientation = simd_quatf(angle: 0, axis: [0, 1, 0]); public var components = ComponentSet(); public func addChild(_ e: Entity, preservingWorldTransform: Bool = false) {}; public func removeChild(_ e: Entity, preservingWorldTransform: Bool = false) {}
  public func look(at: SIMD3<Float>, from: SIMD3<Float>, upVector: SIMD3<Float> = [0, 1, 0], relativeTo: Entity?) {}; @discardableResult public func playAudio(_ r: AudioResource) -> AudioPlaybackController { fatalError() }; public func stopAllAudio() {}
  @MainActor public struct ComponentSet { public mutating func set<C: Component>(_ c: C) {}; public subscript<C: Component>(_ t: C.Type) -> C? { get { nil } set {} } } }
public struct ModelComponent: Component { public var materials: [any Material]; public init(mesh: MeshResource, materials: [any Material]) { self.materials = materials } }
@MainActor @preconcurrency public final class MeshResource: Resource { public init(from: LowLevelMesh) throws {}; init() {}; public static func generateSphere(radius: Float) -> MeshResource { MeshResource() }; public static func generatePlane(width: Float, depth: Float) -> MeshResource { MeshResource() }; public static func generateCone(height: Float, radius: Float) -> MeshResource { MeshResource() }; public static func generateCylinder(height: Float, radius: Float) -> MeshResource { MeshResource() }; public static func generateBox(size: SIMD3<Float>, cornerRadius: Float = 0) -> MeshResource { MeshResource() } }
public struct DynamicLightShadowComponent: Component { public init(castsShadow: Bool) {} }
public struct PointLightComponent: Component { public var intensity: Float; public init(color: UIColor = .white, intensity: Float = 1000, attenuationRadius: Float = 10) { self.intensity = intensity } }
public struct DirectionalLightComponent: Component { public typealias Color = UIColor; public init(color: Color = .white, intensity: Float = 2145.7078, isRealWorldProxy: Bool = false) {}; public struct Shadow: Component { public init(maximumDistance: Float = 5, depthBias: Float = 1) {} } }
public struct PerspectiveCameraComponent: Component { public init(near: Float = 0.01, far: Float = .infinity, fieldOfViewInDegrees: Float = 60) {} }
@MainActor @preconcurrency public final class LowLevelMesh { public init(descriptor: Descriptor) throws {}
  public enum VertexSemantic { case position, normal, tangent, bitangent, color, uv0, uv1, uv2, unspecified }
  public struct Attribute { public init(semantic: VertexSemantic, format: MTLVertexFormat, layoutIndex: Int = 0, offset: Int) {} }
  public struct Layout { public init(bufferIndex: Int, bufferOffset: Int = 0, bufferStride: Int) {} }
  public struct Descriptor { public init() {}; public var vertexCapacity = 0, indexCapacity = 0; public var indexType = MTLIndexType.uint32; public var vertexAttributes: [Attribute] = []; public var vertexLayouts: [Layout] = [] }
  public struct Part { public init(indexOffset: Int = 0, indexCount: Int, topology: MTLPrimitiveType = .triangle, materialIndex: Int = 0, bounds: BoundingBox) {} }
  public struct PartsCollection { public mutating func replaceAll<S: Sequence>(_ s: S) where S.Element == Part {} }
  public var parts = PartsCollection(); public func replaceUnsafeMutableBytes(bufferIndex: Int, _ f: (UnsafeMutableRawBufferPointer) -> Void) {}; public func withUnsafeMutableBytes(bufferIndex: Int, _ f: (UnsafeMutableRawBufferPointer) -> Void) {}; public func withUnsafeMutableIndices(_ f: (UnsafeMutableRawBufferPointer) -> Void) {}; public func replace(bufferIndex: Int, using: any MTLCommandBuffer) -> any MTLBuffer { fatalError() } }
@MainActor @preconcurrency public final class TextureResource: Resource { public enum Semantic { case raw, color, hdrColor, normal, scalar }; public enum MipmapsMode { case none, allocateAll, allocateAndGenerateAll }; public struct CreateOptions { public init(semantic: Semantic?, mipmapsMode: MipmapsMode = .allocateAndGenerateAll) {} }; public init(contentsOf: URL, withName: String? = nil, options: CreateOptions) async throws {} }
@MainActor @preconcurrency public final class EnvironmentResource: Resource { public init(equirectangular: CGImage, withName: String? = nil) async throws {} }
public struct CustomMaterial: Material { public struct CustomMaterialTexture { public init(_ r: TextureResource) {} }; public typealias Texture = CustomMaterialTexture
  public struct SurfaceShader { public init(named: String, in: any MTLLibrary) {} }; public struct GeometryModifier { public init(named: String, in: any MTLLibrary) {} }; public enum LightingModel { case lit, clearcoat, unlit }
  public init(surfaceShader: SurfaceShader, geometryModifier: GeometryModifier? = nil, lightingModel: LightingModel) throws { fatalError() }
  public struct BaseColor { public init(tint: UIColor = .white, texture: Texture? = nil) {} }; public struct EmissiveColor { public init(color: UIColor = .white, texture: Texture? = nil) {} }; public struct Normal { public init(texture: Texture?) {} }; public struct AmbientOcclusion { public init(texture: Texture?) {} }; public struct Roughness { public init(scale: Float = 1, texture: Texture? = nil) {} }; public struct Metallic { public init(scale: Float = 1, texture: Texture? = nil) {} }
  public struct Custom { public var value: SIMD4<Float>; public var texture: Texture? }; public struct Opacity: ExpressibleByFloatLiteral { public init(floatLiteral: Float) {}; public init(scale: Float = 1, texture: Texture? = nil) {} }; public enum Blending { case opaque, transparent(opacity: Opacity) }; public enum FaceCulling { case none, front, back }
  public var baseColor: BaseColor, emissiveColor: EmissiveColor, normal: Normal, roughness: Roughness, metallic: Metallic, ambientOcclusion: AmbientOcclusion, custom: Custom, blending: Blending, faceCulling: FaceCulling; public var opacityThreshold: Float?; public var writesDepth: Bool, readsDepth: Bool }
@MainActor @preconcurrency open class AudioResource: Resource {}
@MainActor @preconcurrency public final class AudioFileResource: AudioResource { public struct Configuration { public init(shouldLoop: Bool = false) {} }; public init(contentsOf: URL, withName: String? = nil, configuration: Configuration) async throws {} }
@MainActor @preconcurrency public final class AudioPlaybackController { public typealias Decibel = Double; public var gain: Decibel = 0; public var isPlaying = false; public func stop() {}; public func seek(to: Duration) {} }
public enum Audio { public typealias Decibel = Double }
public struct SpatialAudioComponent: Component { public var gain: Double = 0; public init(gain: Audio.Decibel = 0, directLevel: Audio.Decibel = 0, reverbLevel: Audio.Decibel = 0) {} }
public struct ChannelAudioComponent: Component { public init(gain: Audio.Decibel = 0) {} }
public protocol Event {}; public protocol EventSource {}
public enum SceneEvents { public struct Update: Event { public let deltaTime: TimeInterval } }
public struct EventSubscription {}
public struct RealityViewCamera { public static let virtual = RealityViewCamera() }
public struct RealityViewEnvironment { public static func skybox(_ r: EnvironmentResource) -> RealityViewEnvironment { .init() } }
@MainActor public struct RealityViewCameraContent { public var camera: RealityViewCamera; public var environment: RealityViewEnvironment; public var audioListener: Entity?; public func add(_ e: Entity) {}; public func subscribe<E: Event>(to: E.Type, on: (any EventSource)? = nil, componentType: (any Component.Type)? = nil, _ f: @escaping (E) -> Void) -> EventSubscription { .init() } }
public struct RealityView: View { public init<P: View>(make: @MainActor @escaping (inout RealityViewCameraContent) async -> Void, update: (@MainActor (inout RealityViewCameraContent) -> Void)? = nil, @ViewBuilder placeholder: () -> P) {}; public var body: Never { return fatalError() } }
public struct MaterialScalarParameter: ExpressibleByFloatLiteral { public init(floatLiteral value: Float) {} }
public struct SimpleMaterial: Material { public init(color: UIColor, roughness: MaterialScalarParameter = 0.5, isMetallic: Bool) {} }
extension NSData { public enum CompressionAlgorithm { case lzfse, lz4, lzma, zlib }; public func decompressed(using: CompressionAlgorithm) throws -> NSData { self } }

public struct Transform { public var matrix = matrix_identity_float4x4; public init() {} }

public final class Scene { public let id: UInt64 = 0 }

public struct MeshBuffer<T> { public init(_ a: [T]) {} }
public enum MeshBuffers { public typealias Positions = MeshBuffer<SIMD3<Float>>; public typealias Normals = MeshBuffer<SIMD3<Float>>; public typealias TextureCoordinates = MeshBuffer<SIMD2<Float>> }
public struct MeshDescriptor { public enum Primitives { case triangles([UInt32]) }; public init(name: String = "") {}
  public var positions = MeshBuffers.Positions([]); public var normals: MeshBuffers.Normals? = nil; public var textureCoordinates: MeshBuffers.TextureCoordinates? = nil; public var primitives: Primitives? = nil }
extension MeshResource { @MainActor public static func generate(from: [MeshDescriptor]) throws -> MeshResource { fatalError() } }
