import StoreKit
import SwiftUI

struct AppView: View {
    @Bindable var model: AppModel
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var presentedSheet: AppSheet?

    @State private var isKeyboardVisible = false
    @State private var rootLayout = RootLayoutState()

    private var layoutDirection: LayoutDirection {
        model.language.resolved.isRightToLeft ? .rightToLeft : .leftToRight
    }

    var body: some View {
        let language = model.language
        let sizeClass = rootLayout.resolved(environment: horizontalSizeClass)
        Group {
            if sizeClass == .regular {
                NavigationSplitView {
                    Sidebar(model: model, onAbout: { presentedSheet = .about })
                        .navigationTitle(AppStrings.text("昆虫世界", "Insect World"))
                        // 侧栏只有 8 行。不限宽时 iPhone Duo 内屏（951pt）会被对半分，详情栏
                        // 反而比折叠后的外屏还窄、图鉴只剩一列
                        .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 300)
                } detail: {
                    DestinationScreen(model: model, onAbout: { presentedSheet = .about })
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                NavigationStack {
                    DestinationScreen(model: model, onAbout: { presentedSheet = .about })
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            // 键盘弹出时收起标签栏：否则它被顶到键盘上方，压住正在写的笔记，只剩一行可见
                            if !isKeyboardVisible {
                                CompactNavigation(model: model)
                            }
                        }
                        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                            isKeyboardVisible = true
                        }
                        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                            isKeyboardVisible = false
                        }
                        // 标签栏收起后得有路收起键盘，否则写笔记时被困在这一页：
                        // 拖动页面即可收起，键盘上方也给一个「完成」
                        .scrollDismissesKeyboard(.interactively)
                        .toolbar {
                            ToolbarItemGroup(placement: .keyboard) {
                                Spacer()
                                Button(AppStrings.text("完成", "Done")) {
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                }
                                .accessibilityIdentifier("keyboard-done")
                            }
                        }
                }
            }
        }
        // 子页面也按稳定后的尺寸类型排版，免得后台那一下临时 compact 让它们跟着跳
        .environment(\.horizontalSizeClass, sizeClass)
        .background(AppTheme.paper)
        .id(language)
        .preferredColorScheme(model.appearance.colorScheme)
        // 布局方向显式传进每个 sheet：原先只挂在主界面上，App 里选了阿拉伯语而系统是英文时，
        // 关于页和付费墙仍按从左到右排版。
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .about:
                AboutView(model: model)
                    .environment(\.layoutDirection, layoutDirection)
            }
        }
        .sheet(item: $model.paywall) { paywall in
            PremiumPaywallView(paywall: paywall, purchases: model.purchases, lockedSpecimenName: model.lockedSpecimenName)
                .environment(\.layoutDirection, layoutDirection)
        }
        .environment(\.layoutDirection, layoutDirection)
        .task { await model.purchases.start() }
        .onChange(of: model.reviewRequestCount) {
            Task { @MainActor in
                // Let the sighting sheet finish closing before iOS shows its prompt.
                try? await Task.sleep(for: .seconds(1))
                requestReview()
            }
        }
        .onChange(of: horizontalSizeClass, initial: true) { _, newValue in
            rootLayout.observe(newValue, isActive: scenePhase == .active)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { rootLayout.becameActive(current: horizontalSizeClass) }
            guard phase != .active else { return }
            model.fieldNotes.flush()
            model.fieldPhotos.flush()
        }
    }
}

private enum AppSheet: String, Identifiable {
    case about
    var id: String { rawValue }
}

private struct Sidebar: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void

    var body: some View {
        List(selection: Binding(
            get: { model.destination },
            set: { if let destination = $0 { model.navigate(to: destination) } }
        )) {
            Section(AppStrings.text("观察室", "Observation room")) {
                ForEach(AppDestination.allCases) { destination in
                    Label(destination.title, systemImage: destination.systemImage)
                        .tag(destination)
                        .accessibilityIdentifier("sidebar-\(destination.rawValue)")
                }
            }

            Section {
                Button {
                    model.surprise()
                } label: {
                    Label(AppStrings.text("随机发现", "Random discovery"), systemImage: "dice")
                }
                .buttonStyle(PressableButtonStyle())

                Button(action: onAbout) {
                    Label(AppStrings.text("关于昆虫世界", "About Insect World"), systemImage: "info.circle")
                }
                .buttonStyle(PressableButtonStyle())

                Button { model.toggleAppearance() } label: {
                    Label(model.appearance.title, systemImage: model.appearance.systemImage)
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
        .listStyle(.sidebar)
    }
}

private struct CompactNavigation: View {
    @Bindable var model: AppModel
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppDestination.allCases) { destination in
                Button {
                    model.navigate(to: destination)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: destination.systemImage)
                            .font(AppTheme.display(.subheadline, weight: .semibold))
                        Text(destination.title)
                            .font(AppTheme.display(.caption2, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(model.destination == destination ? AppTheme.bronze : .secondary)
                    .padding(.vertical, 8)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("tab-\(destination.rawValue)")
                .accessibilityAddTraits(model.destination == destination ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 5)
        .background(reduceTransparency ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.ultraThinMaterial))
        .overlay(alignment: .top) {
            Rectangle().fill(AppTheme.hairline).frame(height: 0.5)
        }
    }
}

private struct DestinationScreen: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void

    var body: some View {
        switch model.destination {
        case .explore:
            MetalExplorerScreen(model: model, onAbout: onAbout)
        case .gallery:
            MetalGalleryScreen(model: model, onAbout: onAbout)
        case .ask:
            MetalAskScreen(model: model, onAbout: onAbout)
        case .lesson:
            MetalLessonScreen(model: model, onAbout: onAbout)
        case .notes:
            MetalNotesScreen(model: model, onAbout: onAbout)
        }
    }
}

struct AppearanceToggle: View {
    @Bindable var model: AppModel

    var body: some View {
        Button { model.toggleAppearance() } label: {
            Label(model.appearance.title, systemImage: model.appearance.systemImage)
        }
        .accessibilityIdentifier("appearance-toggle")
        .accessibilityHint(AppStrings.text("切换浅色纸感图鉴与深色博物馆夜景", "Switch between the light paper catalog and dark museum night."))
    }
}

#Preview("iPhone") {
    AppView(model: AppModel(defaults: UserDefaults(suiteName: "preview")!))
}
