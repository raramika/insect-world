import MetalKit
import SwiftUI

final class MetalCanvasView: MTKView {
    var insectRenderer: MetalInsectRenderer?

    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { becomeFirstResponder() }
    }

    override var keyCommands: [UIKeyCommand]? {
        [
            command(UIKeyCommand.inputLeftArrow, title: AppStrings.text("向左旋转标本", "Rotate specimen left")),
            command(UIKeyCommand.inputRightArrow, title: AppStrings.text("向右旋转标本", "Rotate specimen right")),
            command(UIKeyCommand.inputUpArrow, title: AppStrings.text("向上旋转标本", "Rotate specimen up")),
            command(UIKeyCommand.inputDownArrow, title: AppStrings.text("向下旋转标本", "Rotate specimen down")),
            command("+", title: AppStrings.text("放大标本", "Zoom in")),
            command("-", title: AppStrings.text("缩小标本", "Zoom out")),
            command("0", title: AppStrings.text("复位观察角度", "Reset observation angle"))
        ]
    }

    private func command(_ input: String, title: String) -> UIKeyCommand {
        let command = UIKeyCommand(input: input, modifierFlags: [], action: #selector(handleKeyCommand(_:)))
        command.discoverabilityTitle = title
        // 标本放在 ScrollView 里：不声明优先，方向键会被系统拿去滚动页面
        command.wantsPriorityOverSystemBehavior = true
        return command
    }

    /// VoiceOver 用户没法拖拽旋转或双指缩放：把同样的操作做成转子里的自定义动作。
    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            let actions: [(String, String, () -> Void)] = [
                ("向左旋转标本", "Rotate specimen left", { [weak self] in self?.insectRenderer?.rotate(by: CGPoint(x: -22, y: 0)) }),
                ("向右旋转标本", "Rotate specimen right", { [weak self] in self?.insectRenderer?.rotate(by: CGPoint(x: 22, y: 0)) }),
                ("向上旋转标本", "Rotate specimen up", { [weak self] in self?.insectRenderer?.rotate(by: CGPoint(x: 0, y: -18)) }),
                ("向下旋转标本", "Rotate specimen down", { [weak self] in self?.insectRenderer?.rotate(by: CGPoint(x: 0, y: 18)) }),
                ("放大标本", "Zoom in", { [weak self] in self?.insectRenderer?.zoom(by: 1.18) }),
                ("缩小标本", "Zoom out", { [weak self] in self?.insectRenderer?.zoom(by: 0.85) }),
                ("复位观察角度", "Reset observation angle", { [weak self] in self?.insectRenderer?.resetCamera() }),
            ]
            return actions.map { zh, en, perform in
                UIAccessibilityCustomAction(name: AppStrings.text(zh, en)) { _ in
                    perform()
                    return true
                }
            }
        }
        set {}
    }

    @objc private func handleKeyCommand(_ command: UIKeyCommand) {
        switch command.input {
        case UIKeyCommand.inputLeftArrow:
            insectRenderer?.rotate(by: CGPoint(x: -22, y: 0))
        case UIKeyCommand.inputRightArrow:
            insectRenderer?.rotate(by: CGPoint(x: 22, y: 0))
        case UIKeyCommand.inputUpArrow:
            insectRenderer?.rotate(by: CGPoint(x: 0, y: -18))
        case UIKeyCommand.inputDownArrow:
            insectRenderer?.rotate(by: CGPoint(x: 0, y: 18))
        case "+":
            insectRenderer?.zoom(by: 1.18)
        case "-":
            insectRenderer?.zoom(by: 0.85)
        case "0":
            insectRenderer?.resetCamera()
        default:
            break
        }
    }
}

struct MetalInsectView: UIViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    let species: MetalInsectCatalog.Species
    let spin: Bool
    let mode: MetalInspectionMode
    let focusedAnchor: String?
    let preservesMotionWhileFocusing: Bool
    let zoomToken: Int
    let resetToken: Int
    let cameraPose: MetalCameraPose?
    let onSelectHotspot: (String?) -> Void
    let onCameraPoseChange: (MetalCameraPose) -> Void
    let onError: (String?) -> Void
    let accessibilityIdentifier: String

    init(
        species: MetalInsectCatalog.Species,
        spin: Bool,
        mode: MetalInspectionMode,
        focusedAnchor: String?,
        preservesMotionWhileFocusing: Bool = false,
        zoomToken: Int,
        resetToken: Int,
        cameraPose: MetalCameraPose? = nil,
        onSelectHotspot: @escaping (String?) -> Void,
        onCameraPoseChange: @escaping (MetalCameraPose) -> Void = { _ in },
        onError: @escaping (String?) -> Void,
        accessibilityIdentifier: String = "metal-canvas"
    ) {
        self.species = species
        self.spin = spin
        self.mode = mode
        self.focusedAnchor = focusedAnchor
        self.preservesMotionWhileFocusing = preservesMotionWhileFocusing
        self.zoomToken = zoomToken
        self.resetToken = resetToken
        self.cameraPose = cameraPose
        self.onSelectHotspot = onSelectHotspot
        self.onCameraPoseChange = onCameraPoseChange
        self.onError = onError
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MetalCanvasView {
        let view = MetalCanvasView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.isOpaque = true
        view.backgroundColor = .clear
        // 不设 isAccessibilityElement，上面的标签与提示 VoiceOver 一句都不会读
        view.isAccessibilityElement = true
        view.accessibilityLabel = AppStrings.text("可旋转、缩放和点按部位的三维昆虫标本", "A 3D insect specimen you can rotate, zoom, and inspect by tapping parts")
        view.accessibilityHint = AppStrings.text("可用方向键旋转，加减键缩放，数字零复位观察角度。", "Use arrow keys to rotate, plus and minus to zoom, and zero to reset the view.")
        view.accessibilityIdentifier = accessibilityIdentifier
        view.insectRenderer = MetalInsectRenderer(view: view)
        view.insectRenderer?.onError = { message in
            DispatchQueue.main.async { onError(message) }
        }
        view.insectRenderer?.onCameraPoseChange = { pose in
            DispatchQueue.main.async { onCameraPoseChange(pose) }
        }
        context.coordinator.installGestures(on: view)
        return view
    }

    func updateUIView(_ view: MetalCanvasView, context: Context) {
        guard let renderer = view.insectRenderer else {
            DispatchQueue.main.async { onError(AppStrings.text("此设备无法创建 Metal 渲染器。", "This device cannot create a Metal renderer.")) }
            return
        }
        renderer.onError = { message in
            DispatchQueue.main.async { onError(message) }
        }
        renderer.onCameraPoseChange = { pose in
            DispatchQueue.main.async { onCameraPoseChange(pose) }
        }
        renderer.configure(for: view.traitCollection, isDark: colorScheme == .dark)
        renderer.select(speciesID: species.id, hotspots: species.hotspotTones)
        renderer.spin = spin
        renderer.mode = mode
        context.coordinator.onSelectHotspot = { anchor in
            onSelectHotspot(species.hotspots.first(where: { $0.anchor == anchor })?.id)
        }
        if context.coordinator.lastFocus != focusedAnchor {
            context.coordinator.lastFocus = focusedAnchor
            renderer.focus(
                anchor: species.hotspots.first(where: { $0.id == focusedAnchor })?.anchor,
                pauseMotion: !preservesMotionWhileFocusing
            )
        }
        if context.coordinator.lastZoomToken != zoomToken {
            context.coordinator.lastZoomToken = zoomToken
            renderer.zoom(by: 1.35)
        }
        if context.coordinator.lastResetToken != resetToken {
            context.coordinator.lastResetToken = resetToken
            renderer.resetCamera()
        }
        if context.coordinator.lastCameraPose != cameraPose {
            context.coordinator.lastCameraPose = cameraPose
            if let cameraPose {
                renderer.applyCameraPose(cameraPose)
            } else {
                renderer.clearExternalCameraPose()
            }
        }
    }

    static func dismantleUIView(_ view: MetalCanvasView, coordinator: Coordinator) {
        view.delegate = nil
        view.insectRenderer = nil
    }

    @MainActor
    final class Coordinator: NSObject {
        var onSelectHotspot: (String?) -> Void = { _ in }
        var lastFocus: String?
        var lastZoomToken = 0
        var lastResetToken = 0
        var lastCameraPose: MetalCameraPose?

        func installGestures(on view: MetalCanvasView) {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
            pan.maximumNumberOfTouches = 1
            view.addGestureRecognizer(pan)
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
            view.addGestureRecognizer(pinch)
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
            tap.require(toFail: pan)
            view.addGestureRecognizer(tap)
        }

        @objc private func panned(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view as? MetalCanvasView else { return }
            let movement = recognizer.translation(in: view)
            view.insectRenderer?.rotate(by: movement)
            recognizer.setTranslation(.zero, in: view)
        }

        @objc private func pinched(_ recognizer: UIPinchGestureRecognizer) {
            guard let view = recognizer.view as? MetalCanvasView else { return }
            if recognizer.state == .changed {
                view.insectRenderer?.zoom(by: recognizer.scale)
                recognizer.scale = 1
            }
        }

        @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
            guard let view = recognizer.view as? MetalCanvasView else { return }
            onSelectHotspot(view.insectRenderer?.nearestAnchor(to: recognizer.location(in: view), in: view.bounds))
        }
    }
}
