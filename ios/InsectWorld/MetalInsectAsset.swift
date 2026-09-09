import Foundation
import simd

struct MetalInsectAsset: Sendable {
    struct Part: Sendable {
        let name: String
        let isTransparent: Bool
        let color: SIMD3<Float>
        let roughness: Float
        let metalness: Float
        let clearcoat: Float
        let opacity: Float
        let transmission: Float
        let iridescence: Float
        let emissive: SIMD3<Float>
        let emissiveIntensity: Float
        let vertices: Data
        let indices: Data
        let indexCount: Int
    }

    let radius: Float
    let frameRadius: Float
    let parts: [Part]
    let anchors: [String: SIMD3<Float>]

    static func load(speciesID: String, bundle: Bundle = .main) throws -> MetalInsectAsset {
        // XcodeGen 将 Resources 下的单文件资源扁平化复制到 App 根目录。
        guard let url = bundle.url(forResource: speciesID, withExtension: "iwm") else {
            throw MetalAssetError.missingAsset(speciesID)
        }
        return try decode(Data(contentsOf: url, options: .mappedIfSafe))
    }

    private static func decode(_ data: Data) throws -> MetalInsectAsset {
        var reader = DataReader(data: data)
        guard try reader.data(count: 4) == Data("IWMT".utf8) else { throw MetalAssetError.invalidMagic }
        guard try reader.u16() == 1 else { throw MetalAssetError.unsupportedVersion }
        let partCount = Int(try reader.u16())
        let anchorCount = Int(try reader.u16())
        _ = try reader.u16()
        let radius = try reader.f32()
        let frameRadius = try reader.f32()
        var parts: [Part] = []
        parts.reserveCapacity(partCount)

        for _ in 0..<partCount {
            let name = try reader.string()
            let flags = try reader.u8()
            _ = try reader.u8()
            _ = try reader.u16()
            let color = SIMD3(try reader.f32(), try reader.f32(), try reader.f32())
            let roughness = try reader.f32()
            let metalness = try reader.f32()
            let clearcoat = try reader.f32()
            let opacity = try reader.f32()
            let transmission = try reader.f32()
            let iridescence = try reader.f32()
            let emissive = SIMD3(try reader.f32(), try reader.f32(), try reader.f32())
            let emissiveIntensity = try reader.f32()
            let vertexCount = Int(try reader.u32())
            let indexCount = Int(try reader.u32())
            let vertices = try reader.data(count: vertexCount * 6 * MemoryLayout<Float>.size)
            let indices = try reader.data(count: indexCount * MemoryLayout<UInt32>.size)
            parts.append(Part(
                name: name,
                isTransparent: flags & 1 == 1,
                color: color,
                roughness: roughness,
                metalness: metalness,
                clearcoat: clearcoat,
                opacity: opacity,
                transmission: transmission,
                iridescence: iridescence,
                emissive: emissive,
                emissiveIntensity: emissiveIntensity,
                vertices: vertices,
                indices: indices,
                indexCount: indexCount
            ))
        }

        var anchors: [String: SIMD3<Float>] = [:]
        anchors.reserveCapacity(anchorCount)
        for _ in 0..<anchorCount {
            anchors[try reader.string()] = SIMD3(try reader.f32(), try reader.f32(), try reader.f32())
        }
        return MetalInsectAsset(radius: radius, frameRadius: frameRadius, parts: parts, anchors: anchors)
    }
}

enum MetalAssetError: LocalizedError {
    case missingAsset(String)
    case invalidMagic
    case unsupportedVersion
    case truncated
    case invalidString

    var errorDescription: String? {
        switch self {
        case .missingAsset(let id): AppStrings.text("缺少 Metal 昆虫模型：\(id)", "Missing Metal insect model: \(id)")
        case .invalidMagic: AppStrings.text("Metal 昆虫模型文件格式错误", "Metal insect model file has an invalid format")
        case .unsupportedVersion: AppStrings.text("Metal 昆虫模型版本不受支持", "Metal insect model version is not supported")
        case .truncated: AppStrings.text("Metal 昆虫模型文件不完整", "Metal insect model file is incomplete")
        case .invalidString: AppStrings.text("Metal 昆虫模型包含无效文本", "Metal insect model contains invalid text")
        }
    }
}

private struct DataReader {
    let source: Data
    private(set) var offset = 0

    init(data: Data) { source = data }

    mutating func data(count: Int) throws -> Data {
        guard count >= 0, offset <= source.count - count else { throw MetalAssetError.truncated }
        defer { offset += count }
        return source.subdata(in: offset..<(offset + count))
    }

    mutating func u8() throws -> UInt8 {
        guard offset < source.count else { throw MetalAssetError.truncated }
        defer { offset += 1 }
        return source[offset]
    }

    mutating func u16() throws -> UInt16 {
        let value = try load(UInt16.self, byteCount: 2)
        return UInt16(littleEndian: value)
    }

    mutating func u32() throws -> UInt32 {
        let value = try load(UInt32.self, byteCount: 4)
        return UInt32(littleEndian: value)
    }

    mutating func f32() throws -> Float {
        Float(bitPattern: try u32())
    }

    mutating func string() throws -> String {
        let length = Int(try u16())
        guard length <= source.count - offset else { throw MetalAssetError.truncated }
        let value = String(decoding: source[offset..<(offset + length)], as: UTF8.self)
        offset += length
        guard value.utf8.count == length else {
            throw MetalAssetError.invalidString
        }
        return value
    }

    private mutating func load<T>(_ type: T.Type, byteCount: Int) throws -> T {
        guard byteCount <= source.count - offset else { throw MetalAssetError.truncated }
        let value = source.withUnsafeBytes { bytes in
            bytes.loadUnaligned(fromByteOffset: offset, as: T.self)
        }
        offset += byteCount
        return value
    }
}
