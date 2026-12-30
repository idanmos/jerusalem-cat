// Empty shapes of Apple's modules, written by hand from the documentation. With them the whole app is type-checked on Linux (check.sh):
// it catches wrong names, types and missing `await`, as far as these lines are right. It proves nothing about what the real frameworks do.
import Foundation
public protocol MTLDevice: AnyObject { func makeDefaultLibrary() -> (any MTLLibrary)?; func makeCommandQueue() -> (any MTLCommandQueue)?; func makeComputePipelineState(function: any MTLFunction) throws -> any MTLComputePipelineState; func makeBuffer(bytes: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)? }
extension MTLDevice { public func makeBuffer(bytes: UnsafeRawPointer, length: Int) -> (any MTLBuffer)? { nil } }
public struct MTLResourceOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue } }
public func MTLCreateSystemDefaultDevice() -> (any MTLDevice)? { nil }
public protocol MTLLibrary: AnyObject { func makeFunction(name: String) -> (any MTLFunction)? }
public protocol MTLFunction: AnyObject {}
public protocol MTLBuffer: AnyObject { func contents() -> UnsafeMutableRawPointer }
public protocol MTLCommandQueue: AnyObject { func makeCommandBuffer() -> (any MTLCommandBuffer)? }
public protocol MTLTexture: AnyObject { var width: Int { get }; var height: Int { get } }
public protocol MTLCommandBuffer: AnyObject { func makeComputeCommandEncoder() -> (any MTLComputeCommandEncoder)?; func commit() }
public protocol MTLComputePipelineState: AnyObject { var threadExecutionWidth: Int { get }; var maxTotalThreadsPerThreadgroup: Int { get } }
public struct MTLSize { public init(width: Int, height: Int, depth: Int) {} }
public protocol MTLComputeCommandEncoder: AnyObject { func setComputePipelineState(_ s: any MTLComputePipelineState); func setBuffer(_ b: (any MTLBuffer)?, offset: Int, index: Int); func setBytes(_ b: UnsafeRawPointer, length: Int, index: Int); func setTexture(_ t: (any MTLTexture)?, index: Int); func dispatchThreadgroups(_ s: MTLSize, threadsPerThreadgroup: MTLSize); func dispatchThreads(_ s: MTLSize, threadsPerThreadgroup: MTLSize); func endEncoding() }
public enum MTLVertexFormat { case float2, float3, float4, char4Normalized, uchar4Normalized }
public enum MTLIndexType { case uint16, uint32 }
public enum MTLPrimitiveType { case triangle }
