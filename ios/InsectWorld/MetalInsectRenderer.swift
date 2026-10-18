import MetalKit
import simd
import UIKit

enum MetalInspectionMode: UInt32, CaseIterable, Identifiable {
    case normal
    case section
    case layers

    var id: UInt32 { rawValue }
    var title: String {
        switch self {
        case .normal: AppStrings.text("标准", "Standard")
        case .section: AppStrings.text("剖切", "Section")
        case .layers: AppStrings.text("分层", "Layers")
        }
    }
    var systemImage: String {
        switch self {
        case .normal: "viewfinder"
        case .section: "view.3d"
        case .layers: "square.3.layers.3d"
        }
    }
}

private struct MetalMarkerVertex {
    var position: SIMD3<Float>
    var color: SIMD4<Float>
}

struct MetalFrameUniforms {
    var viewProjectionMatrix: simd_float4x4
    var cameraPosition: SIMD4<Float>
    var keyLightDirection: SIMD4<Float>
    var fillLightDirection: SIMD4<Float>
    var mode: UInt32
    /// 与 Metal 端 FrameUniforms 逐字段对齐（共 128 字节）：mode 之后是 float + float2。
    var markerPointSize: Float
    var padding = SIMD2<Float>(repeating: 0)
}

/// 标注圆环的视觉直径与点击半径，单位是点（pt），绘制/命中时再乘屏幕缩放。
private enum MarkerMetrics {
    static let diameterPoints: Float = 16
    static let hitRadiusPoints: Float = 22
}

/// Camera data is normalized to the specimen radius, so two differently sized
/// insects can share a meaningful angle and relative zoom in comparison mode.
struct MetalCameraPose: Equatable {
    var yaw: Float
    var pitch: Float
    var relativeDistance: Float
}

private struct MetalMaterialUniforms {
    var baseColorOpacity: SIMD4<Float>
    var surface: SIMD4<Float>
    var emissiveIridescence: SIMD4<Float>
}

private struct MetalGroundUniforms {
    var center: SIMD4<Float>
    var extentOpacity: SIMD4<Float>
}

@MainActor
final class MetalInsectRenderer: NSObject, MTKViewDelegate {
    private struct DrawPart {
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
        let vertexBuffer: MTLBuffer
        let indexBuffer: MTLBuffer
        let indexCount: Int

        init(asset: MetalInsectAsset.Part, vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer) {
            name = asset.name
            isTransparent = asset.isTransparent
            color = asset.color
            roughness = asset.roughness
            metalness = asset.metalness
            clearcoat = asset.clearcoat
            opacity = asset.opacity
            transmission = asset.transmission
            iridescence = asset.iridescence
            emissive = asset.emissive
            emissiveIntensity = asset.emissiveIntensity
            self.vertexBuffer = vertexBuffer
            self.indexBuffer = indexBuffer
            indexCount = asset.indexCount
        }
    }

    private struct PreparedSpecies {
        let parts: [DrawPart]
        let anchors: [String: SIMD3<Float>]
        let frameRadius: Float
        let ground: GroundBounds
    }

    private struct GroundBounds {
        let center: SIMD3<Float>
        let extent: SIMD2<Float>
    }

    private weak var view: MTKView?
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let opaquePipeline: MTLRenderPipelineState
    private let transparentPipeline: MTLRenderPipelineState
    private let shadowPipeline: MTLRenderPipelineState
    private let markerPipeline: MTLRenderPipelineState
    private let depthState: MTLDepthStencilState
    private let shadowDepthState: MTLDepthStencilState
    private var parts: [DrawPart] = []
    private var anchors: [String: SIMD3<Float>] = [:]
    private var markerBuffer: MTLBuffer?
    private var markerCount = 0
    /// 当前画面上装着的物种（只读暴露给测试）
    private(set) var currentSpeciesID: String?
    private var recentSpecies: [String: PreparedSpecies] = [:]
    private var recentSpeciesOrder: [String] = []
    private var loadingSpeciesID: String?
    private var selectionTask: Task<Void, Never>?
    private var frameRadius: Float = 1
    private var ground = GroundBounds(center: .zero, extent: SIMD2(repeating: 0.5))
    private var groundOpacity: Float = 0.16
    private var yaw: Float = -0.82
    private var pitch: Float = 0.22
    private var distance: Float = 3
    private var target = SIMD3<Float>(repeating: 0)
    private var goalTarget: SIMD3<Float>?
    private var goalDistance: Float?
    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var latestViewProjection = matrix_identity_float4x4
    private var latestDrawableSize = CGSize.zero
    private var pauseSpinUntil: CFTimeInterval = 0
    private var needsInitialFit = false
    private let maxRecentSpecies = 3

    var spin = true {
        didSet {
            view?.isPaused = !spin
            requestFrame()
        }
    }
    var mode: MetalInspectionMode = .normal { didSet { requestFrame() } }
    var onError: ((String?) -> Void)?
    var onCameraPoseChange: ((MetalCameraPose) -> Void)?
    private var externallyControlledCamera: MetalCameraPose?

    init?(view: MTKView) {
        guard let device = view.device ?? MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let vertex = library.makeFunction(name: "insectVertex"),
              let fragment = library.makeFunction(name: "insectFragment"),
              let groundVertex = library.makeFunction(name: "groundVertex"),
              let groundFragment = library.makeFunction(name: "groundShadowFragment"),
              let markerVertex = library.makeFunction(name: "hotspotVertex"),
              let markerFragment = library.makeFunction(name: "hotspotFragment") else {
            return nil
        }
        self.view = view
        self.device = device
        self.commandQueue = commandQueue
        let opaque = MTLRenderPipelineDescriptor()
        opaque.vertexFunction = vertex
        opaque.fragmentFunction = fragment
        opaque.colorAttachments[0].pixelFormat = view.colorPixelFormat
        opaque.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        let transparent = opaque.copy() as! MTLRenderPipelineDescriptor
        transparent.colorAttachments[0].isBlendingEnabled = true
        transparent.colorAttachments[0].rgbBlendOperation = .add
        transparent.colorAttachments[0].alphaBlendOperation = .add
        transparent.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        transparent.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        transparent.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        transparent.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        let shadows = MTLRenderPipelineDescriptor()
        shadows.vertexFunction = groundVertex
        shadows.fragmentFunction = groundFragment
        shadows.colorAttachments[0].pixelFormat = view.colorPixelFormat
        shadows.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        shadows.colorAttachments[0].isBlendingEnabled = true
        shadows.colorAttachments[0].rgbBlendOperation = .add
        shadows.colorAttachments[0].alphaBlendOperation = .add
        shadows.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        shadows.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        shadows.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        shadows.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        let markers = MTLRenderPipelineDescriptor()
        markers.vertexFunction = markerVertex
        markers.fragmentFunction = markerFragment
        markers.colorAttachments[0].pixelFormat = view.colorPixelFormat
        markers.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        markers.colorAttachments[0].isBlendingEnabled = true
        markers.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        markers.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        markers.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        markers.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        do {
            opaquePipeline = try device.makeRenderPipelineState(descriptor: opaque)
            transparentPipeline = try device.makeRenderPipelineState(descriptor: transparent)
            shadowPipeline = try device.makeRenderPipelineState(descriptor: shadows)
            markerPipeline = try device.makeRenderPipelineState(descriptor: markers)
        } catch {
            return nil
        }
        let depth = MTLDepthStencilDescriptor()
        depth.depthCompareFunction = .less
        depth.isDepthWriteEnabled = true
        guard let depthState = device.makeDepthStencilState(descriptor: depth) else { return nil }
        self.depthState = depthState
        let shadowDepth = MTLDepthStencilDescriptor()
        shadowDepth.depthCompareFunction = .always
        shadowDepth.isDepthWriteEnabled = false
        guard let shadowDepthState = device.makeDepthStencilState(descriptor: shadowDepth) else { return nil }
        self.shadowDepthState = shadowDepthState
        super.init()
        view.device = device
        view.delegate = self
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.depthStencilPixelFormat = .depth32Float
        view.clearColor = MTLClearColor(red: 0.91, green: 0.93, blue: 0.89, alpha: 1)
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 60
        view.isPaused = false
        // 转动时维持连续帧；静止时由交互与状态变更请求单帧，避免展台空转。
        view.enableSetNeedsDisplay = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    deinit {
        selectionTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    func select(speciesID: String, hotspots: [(anchor: String, tone: SIMD4<Float>)]) {
        if currentSpeciesID == speciesID {
            // 正在加载 B 时又点回画面上的 A：把 B 的加载取消掉。否则 B 稍后装上来，
            // 标题写着 A、画面却是 B（快速切换或在对照台里换标本时都会碰到）。
            if loadingSpeciesID != nil {
                selectionTask?.cancel()
                selectionTask = nil
                loadingSpeciesID = nil
            }
            updateMarkers(hotspots)
            return
        }
        guard loadingSpeciesID != speciesID else {
            updateMarkers(hotspots)
            return
        }
        selectionTask?.cancel()
        loadingSpeciesID = speciesID

        if let cached = recentSpecies[speciesID] {
            touchCache(speciesID)
            install(cached, speciesID: speciesID, hotspots: hotspots)
            return
        }

        // File decoding and binary parsing are CPU work; keep it away from the
        // main actor. Metal buffers are created only after the asset returns to
        // this actor because they belong to this renderer's device.
        selectionTask = Task { [weak self] in
            do {
                let asset = try await Task.detached(priority: .userInitiated) {
                    try MetalInsectAsset.load(speciesID: speciesID)
                }.value
                guard !Task.isCancelled else { return }
                guard let self else { return }
                let prepared = try self.preparedSpecies(from: asset, speciesID: speciesID)
                self.install(prepared, speciesID: speciesID, hotspots: hotspots)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                self?.loadingSpeciesID = nil
                self?.onError?(error.localizedDescription)
            }
        }
    }

    private func preparedSpecies(from asset: MetalInsectAsset, speciesID: String) throws -> PreparedSpecies {
        let prepared = PreparedSpecies(
            parts: try asset.parts.map { part in
                guard let vertices = part.vertices.withUnsafeBytes({
                    device.makeBuffer(bytes: $0.baseAddress!, length: part.vertices.count, options: .storageModeShared)
                }), let indices = part.indices.withUnsafeBytes({
                    device.makeBuffer(bytes: $0.baseAddress!, length: part.indices.count, options: .storageModeShared)
                }) else { throw MetalAssetError.truncated }
                // DrawPart 有意不持有原始 Data，避免缓存同时保留 CPU 和 GPU 两份网格。
                return DrawPart(asset: part, vertexBuffer: vertices, indexBuffer: indices)
            },
            anchors: asset.anchors,
            frameRadius: max(asset.frameRadius, 0.001),
            ground: Self.groundBounds(for: asset.parts, frameRadius: max(asset.frameRadius, 0.001))
        )
        recentSpecies[speciesID] = prepared
        touchCache(speciesID)
        while recentSpeciesOrder.count > maxRecentSpecies {
            recentSpecies.removeValue(forKey: recentSpeciesOrder.removeFirst())
        }
        return prepared
    }

    private func install(
        _ prepared: PreparedSpecies,
        speciesID: String,
        hotspots: [(anchor: String, tone: SIMD4<Float>)]
    ) {
        parts = prepared.parts
        anchors = prepared.anchors
        frameRadius = prepared.frameRadius
        ground = prepared.ground
        currentSpeciesID = speciesID
        loadingSpeciesID = nil
        target = .zero
        goalTarget = nil
        if let externallyControlledCamera {
            apply(externallyControlledCamera)
        } else {
            distance = frameRadius * 3
            goalDistance = distance
        }
        needsInitialFit = true
        updateMarkers(hotspots)
        requestFrame()
    }

    /// 由导出的实际顶点求展品在地面的投影，而不是以固定圆盘猜测尺寸。
    /// 这样翅展很大的蝶、长角甲与细长竹节虫都能获得比例正确的接触阴影。
    private static func groundBounds(for parts: [MetalInsectAsset.Part], frameRadius: Float) -> GroundBounds {
        var minimum = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maximum = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        var vertexCount = 0

        for part in parts {
            part.vertices.withUnsafeBytes { bytes in
                // 顶点格式为 position/normal 两个 packed_float3，共 24 字节。
                for offset in stride(from: 0, to: bytes.count, by: 24) where offset + 12 <= bytes.count {
                    let position = SIMD3(
                        bytes.loadUnaligned(fromByteOffset: offset, as: Float.self),
                        bytes.loadUnaligned(fromByteOffset: offset + 4, as: Float.self),
                        bytes.loadUnaligned(fromByteOffset: offset + 8, as: Float.self)
                    )
                    minimum = simd_min(minimum, position)
                    maximum = simd_max(maximum, position)
                    vertexCount += 1
                }
            }
        }

        guard vertexCount > 0 else {
            return GroundBounds(center: .zero, extent: SIMD2(repeating: frameRadius * 0.55))
        }
        let center = (minimum + maximum) * 0.5
        // 阴影略小于完整翼展，并在纵向延展，读起来像柔和的博物馆展台接触阴影。
        let extent = SIMD2(
            max((maximum.x - minimum.x) * 0.42, frameRadius * 0.30),
            max((maximum.z - minimum.z) * 0.46, frameRadius * 0.24)
        )
        return GroundBounds(
            center: SIMD3(center.x, minimum.y - max(frameRadius * 0.018, 0.006), center.z),
            extent: extent
        )
    }

    private func touchCache(_ speciesID: String) {
        recentSpeciesOrder.removeAll { $0 == speciesID }
        recentSpeciesOrder.append(speciesID)
    }

    @objc private func handleMemoryWarning() {
        guard let currentSpeciesID, let current = recentSpecies[currentSpeciesID] else {
            recentSpecies.removeAll()
            recentSpeciesOrder.removeAll()
            return
        }
        recentSpecies = [currentSpeciesID: current]
        recentSpeciesOrder = [currentSpeciesID]
    }

    func configure(for traits: UITraitCollection, isDark: Bool) {
        // iPad 的观察台保留 60fps；低电量 iPhone 则以 30fps 维持手势响应和温度预算。
        // 非自动旋转状态在 spin 的 didSet 中立即暂停，不持续占用 GPU。
        let isPad = traits.userInterfaceIdiom == .pad
        view?.preferredFramesPerSecond = isPad || !ProcessInfo.processInfo.isLowPowerModeEnabled ? 60 : 30
        // MTKView 的 UIKit trait 在 SwiftUI `.preferredColorScheme` 切换时可能滞后，
        // 因此由外层显式传入最终色彩意图，保证舞台与界面同帧换景。
        view?.clearColor = isDark
            ? MTLClearColor(red: 0.038, green: 0.062, blue: 0.047, alpha: 1)
            : MTLClearColor(red: 0.955, green: 0.925, blue: 0.865, alpha: 1)
        groundOpacity = isDark ? 0.24 : 0.16
    }

    /// 导览可以保持展台运动；手动点按部位则短暂停转，让用户更易观察细节。
    func focus(anchor: String?, pauseMotion: Bool = true) {
        guard let anchor, let point = anchors[anchor] else {
            goalTarget = .zero
            goalDistance = fittedDistance(aspect: currentAspect)
            requestFrame()
            return
        }
        goalTarget = point
        goalDistance = frameRadius * 0.95
        if pauseMotion {
            pauseSpinUntil = CACurrentMediaTime() + 3
        }
        requestFrame()
    }

    func resetCamera() {
        yaw = -0.82
        pitch = 0.22
        goalTarget = .zero
        goalDistance = fittedDistance(aspect: currentAspect)
        requestFrame()
        reportCameraPose()
    }

    func rotate(by translation: CGPoint) {
        yaw -= Float(translation.x) * 0.010
        pitch = min(max(pitch - Float(translation.y) * 0.010, -1.12), 1.12)
        pauseSpinUntil = CACurrentMediaTime() + 3
        requestFrame()
        reportCameraPose()
    }

    func zoom(by scale: CGFloat) {
        distance = min(max(distance / Float(scale), frameRadius * 0.72), frameRadius * 6)
        goalDistance = distance
        pauseSpinUntil = CACurrentMediaTime() + 3
        requestFrame()
        reportCameraPose()
    }

    func applyCameraPose(_ pose: MetalCameraPose) {
        externallyControlledCamera = pose
        apply(pose)
        requestFrame()
    }

    func clearExternalCameraPose() {
        externallyControlledCamera = nil
    }

    private func apply(_ pose: MetalCameraPose) {
        yaw = pose.yaw
        pitch = min(max(pose.pitch, -1.12), 1.12)
        let minimum = frameRadius * 0.72
        let maximum = frameRadius * 6
        distance = min(max(frameRadius * pose.relativeDistance, minimum), maximum)
        goalDistance = distance
    }

    private func reportCameraPose() {
        let radius = max(frameRadius, 0.001)
        onCameraPoseChange?(MetalCameraPose(yaw: yaw, pitch: pitch, relativeDistance: distance / radius))
    }

    func nearestAnchor(to point: CGPoint, in bounds: CGRect) -> String? {
        guard latestDrawableSize.width > 0, latestDrawableSize.height > 0 else { return nil }
        let scaleX = latestDrawableSize.width / max(bounds.width, 1)
        let scaleY = latestDrawableSize.height / max(bounds.height, 1)
        let touch = SIMD2<Float>(Float(point.x * scaleX), Float(point.y * scaleY))
        var result: (name: String, distance: Float)?
        for (name, anchor) in anchors {
            let projected = latestViewProjection * SIMD4(anchor, 1)
            guard projected.w > 0 else { continue }
            let ndc = SIMD3(projected.x, projected.y, projected.z) / projected.w
            guard abs(ndc.x) <= 1, abs(ndc.y) <= 1, ndc.z >= 0, ndc.z <= 1 else { continue }
            let screen = SIMD2<Float>(
                (ndc.x + 1) * 0.5 * Float(latestDrawableSize.width),
                (1 - ndc.y) * 0.5 * Float(latestDrawableSize.height)
            )
            let distance = simd_length(screen - touch)
            // 命中半径按点换算成 drawable 像素：原先写死 30 像素，3x 屏上只有 10pt
            if distance < MarkerMetrics.hitRadiusPoints * Float(scaleX), result.map({ distance < $0.distance }) ?? true {
                result = (name, distance)
            }
        }
        return result?.name
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        latestDrawableSize = size
        requestFrame()
    }

    func draw(in view: MTKView) {
        guard let descriptor = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else { return }
        let now = CACurrentMediaTime()
        let delta = min(Float(now - lastFrameTime), 1.0 / 20.0)
        lastFrameTime = now
        if spin, now >= pauseSpinUntil { yaw += delta * 0.14 }
        let aspect = Float(max(view.drawableSize.width, 1) / max(view.drawableSize.height, 1))
        if needsInitialFit {
            distance = fittedDistance(aspect: aspect)
            goalDistance = distance
            needsInitialFit = false
        }
        if let goal = goalTarget {
            target += (goal - target) * (1 - pow(0.0015, delta))
            if simd_length(goal - target) < frameRadius * 0.004 { goalTarget = nil }
        }
        if let goal = goalDistance {
            distance += (goal - distance) * (1 - pow(0.0015, delta))
            if abs(goal - distance) < frameRadius * 0.004 { goalDistance = nil }
        }
        // 动态导览使用缓慢移动的主、辅光，而非臆造翅膀或足部的骨骼动画。
        // 这样所有导出模型都能以相同的方式显出鞘翅、翅脉和体表起伏。
        let presentationTime = Float(now)
        let lightingPhase = now >= pauseSpinUntil ? presentationTime : 0
        let keyLight = simd_normalize(SIMD3(
            0.50 + sin(lightingPhase * 0.42) * 0.12,
            0.75 + cos(lightingPhase * 0.31) * 0.045,
            0.55 + cos(lightingPhase * 0.42) * 0.12
        ))
        let fillLight = simd_normalize(SIMD3(
            -0.70 + cos(lightingPhase * 0.28) * 0.06,
            0.35,
            -0.60 + sin(lightingPhase * 0.28) * 0.06
        ))
        let eye = target + SIMD3(
            sin(yaw) * cos(pitch) * distance,
            sin(pitch) * distance,
            cos(yaw) * cos(pitch) * distance
        )
        let viewMatrix = lookAt(eye: eye, target: target, up: SIMD3(0, 1, 0))
        let projection = perspective(fov: 34 * .pi / 180, aspect: aspect, near: max(frameRadius * 0.02, 0.01), far: frameRadius * 12)
        let frame = MetalFrameUniforms(
            viewProjectionMatrix: projection * viewMatrix,
            cameraPosition: SIMD4(eye, 1),
            keyLightDirection: SIMD4(keyLight, 0),
            fillLightDirection: SIMD4(fillLight, 0),
            mode: mode.rawValue,
            markerPointSize: MarkerMetrics.diameterPoints * Float(view.drawableSize.width / max(view.bounds.width, 1))
        )
        latestViewProjection = frame.viewProjectionMatrix
        latestDrawableSize = view.drawableSize
        encoder.setCullMode(.none)
        var frameUniforms = frame
        var groundUniforms = MetalGroundUniforms(
            center: SIMD4(ground.center, 1),
            extentOpacity: SIMD4(ground.extent.x, ground.extent.y, groundOpacity, 0)
        )
        // 阴影先绘制且不写入深度；随后模型会自然覆盖其接触区域。
        encoder.setRenderPipelineState(shadowPipeline)
        encoder.setDepthStencilState(shadowDepthState)
        encoder.setVertexBytes(&frameUniforms, length: MemoryLayout<MetalFrameUniforms>.stride, index: 1)
        encoder.setVertexBytes(&groundUniforms, length: MemoryLayout<MetalGroundUniforms>.stride, index: 2)
        encoder.setFragmentBytes(&groundUniforms, length: MemoryLayout<MetalGroundUniforms>.stride, index: 2)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.setDepthStencilState(depthState)
        encoder.setFragmentBytes(&frameUniforms, length: MemoryLayout<MetalFrameUniforms>.stride, index: 0)
        for transparent in [false, true] {
            encoder.setRenderPipelineState(transparent ? transparentPipeline : opaquePipeline)
            for part in parts {
                let opacity: Float = mode == .layers ? min(part.opacity, 0.48) : part.opacity
                // 分层模式中壳层同样需要混合管线，否则 alpha 会被忽略。
                let shouldBlend = part.isTransparent || opacity < 0.999
                guard shouldBlend == transparent else { continue }
                var material = MetalMaterialUniforms(
                    baseColorOpacity: SIMD4(part.color, opacity),
                    surface: SIMD4(part.roughness, part.metalness, part.clearcoat, part.transmission),
                    emissiveIridescence: SIMD4(part.emissive * part.emissiveIntensity, part.iridescence)
                )
                encoder.setVertexBuffer(part.vertexBuffer, offset: 0, index: 0)
                encoder.setFragmentBytes(&material, length: MemoryLayout<MetalMaterialUniforms>.stride, index: 1)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: part.indexCount,
                    indexType: .uint32,
                    indexBuffer: part.indexBuffer,
                    indexBufferOffset: 0
                )
            }
        }
        if let markerBuffer, markerCount > 0, mode != .section {
            encoder.setRenderPipelineState(markerPipeline)
            encoder.setVertexBuffer(markerBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&frameUniforms, length: MemoryLayout<MetalFrameUniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: markerCount)
        }
        encoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func updateMarkers(_ hotspots: [(anchor: String, tone: SIMD4<Float>)]) {
        let vertices = hotspots.compactMap { hotspot -> MetalMarkerVertex? in
            guard let position = anchors[hotspot.anchor] else { return nil }
            return MetalMarkerVertex(position: position, color: hotspot.tone)
        }
        markerCount = vertices.count
        markerBuffer = vertices.isEmpty ? nil : vertices.withUnsafeBytes {
            device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
        }
    }

    private func requestFrame() {
        view?.draw()
    }

    private var currentAspect: Float {
        Float(max(latestDrawableSize.width, 1) / max(latestDrawableSize.height, 1))
    }

    private func fittedDistance(aspect: Float) -> Float {
        let verticalFOV: Float = 34 * .pi / 180
        let horizontalFOV = 2 * atan(tan(verticalFOV * 0.5) * aspect)
        return frameRadius / sin(min(verticalFOV, horizontalFOV) * 0.5) * 1.12
    }
}

private func perspective(fov: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
    let y = 1 / tan(fov * 0.5)
    let x = y / aspect
    let z = far / (near - far)
    return simd_float4x4(columns: (
        SIMD4(x, 0, 0, 0),
        SIMD4(0, y, 0, 0),
        SIMD4(0, 0, z, -1),
        SIMD4(0, 0, z * near, 0)
    ))
}

private func lookAt(eye: SIMD3<Float>, target: SIMD3<Float>, up: SIMD3<Float>) -> simd_float4x4 {
    let z = simd_normalize(eye - target)
    let x = simd_normalize(simd_cross(up, z))
    let y = simd_cross(z, x)
    return simd_float4x4(columns: (
        SIMD4(x.x, y.x, z.x, 0),
        SIMD4(x.y, y.y, z.y, 0),
        SIMD4(x.z, y.z, z.z, 0),
        SIMD4(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)
    ))
}
