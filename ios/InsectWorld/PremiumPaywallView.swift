import StoreKit
import SwiftUI

struct PremiumPaywallView: View {
    let purchases: PurchaseStore
    let lockedSpecimenName: String?
    @State private var activePaywall: PremiumPaywall
    @Environment(\.dismiss) private var dismiss

    init(paywall: PremiumPaywall, purchases: PurchaseStore, lockedSpecimenName: String? = nil) {
        self.purchases = purchases
        self.lockedSpecimenName = lockedSpecimenName
        _activePaywall = State(initialValue: InsectWorldReleaseFeatures.aiSubscriptionsEnabled ? paywall : .catalog)
    }

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var title: String {
        switch activePaywall {
        case .catalog: copy("解锁完整图鉴", "Unlock the full catalog")
        case .ai: copy("升级 AI Pro", "Upgrade to AI Pro")
        }
    }

    private var subtitle: String {
        switch activePaywall {
        case .catalog: copy("一次购买，永久解锁完整图鉴的所有 3D 标本、讲解与测验。", "One purchase unlocks all 3D specimens, lessons, and quizzes in the full catalog.")
        case .ai: copy("在线 AI 讲解可在你的 iPhone 与 iPad 间恢复；本地离线回答始终可用。", "Online AI explanations restore across your iPhone and iPad. Local offline answers always remain available.")
        }
    }

    private var productIDs: [String] {
        switch activePaywall {
        case .catalog: [InsectWorldProductID.catalogLifetime]
        case .ai: [InsectWorldProductID.aiYearly, InsectWorldProductID.aiMonthly]
        }
    }

    @ViewBuilder
    private func noticeLabel(_ notice: PurchaseNotice) -> some View {
        switch notice {
        case .pendingApproval:
            Label(copy("购买正在等待批准（例如家长同意）。批准后会自动解锁。", "Your purchase is waiting for approval (for example, from a parent). It unlocks automatically once approved."), systemImage: "hourglass")
                .foregroundStyle(.secondary)
        case .restored:
            Label(copy("已恢复你的购买。", "Your purchase has been restored."), systemImage: "checkmark.circle")
                .foregroundStyle(.green)
        case .nothingToRestore:
            Label(copy("这个 Apple 账户下没有可恢复的购买。", "No purchases to restore for this Apple Account."), systemImage: "info.circle")
                .foregroundStyle(.secondary)
        case .storeUnavailable:
            Label(copy("暂时无法连接 App Store，请检查网络后重试。", "Can’t reach the App Store right now. Check your connection and try again."), systemImage: "wifi.exclamationmark")
                .foregroundStyle(.orange)
        case .purchaseFailed:
            Label(copy("购买暂未完成。你可以稍后重试，或使用“恢复购买”。", "The purchase did not complete. You can try again later or restore purchases."), systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Image(systemName: activePaywall == .catalog ? "cube.transparent" : "sparkles")
                        .font(.system(size: 42, weight: .medium))
                        .foregroundStyle(AppTheme.bronze)
                        .frame(width: 78, height: 78)
                        .background(AppTheme.bronze.opacity(0.13), in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                    VStack(alignment: .leading, spacing: 9) {
                        Text(title).font(AppTheme.display(.largeTitle, weight: .bold)).foregroundStyle(AppTheme.ink)
                        if activePaywall == .catalog, let lockedSpecimenName {
                            Text(lockedSpecimenName)
                                .font(.headline)
                                .foregroundStyle(AppTheme.bronze)
                                .accessibilityIdentifier("purchase-locked-specimen")
                        }
                        Text(subtitle).font(.body).foregroundStyle(.secondary)
                    }

                    if InsectWorldReleaseFeatures.aiSubscriptionsEnabled {
                        Picker(copy("会员类型", "Membership option"), selection: $activePaywall) {
                            Text(copy("完整图鉴", "Full Catalog"))
                                .tag(PremiumPaywall.catalog)
                            Text("AI Pro")
                                .tag(PremiumPaywall.ai)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("purchase-category-picker")
                    }

                    benefits

                    if purchases.isLoading && purchases.products.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(copy("正在加载购买选项…", "Loading purchase options…"))
                        }
                        .foregroundStyle(.secondary)
                    } else {
                        ForEach(productIDs, id: \.self) { id in
                            if let product = purchases.products[id] {
                                productCard(product)
                            }
                        }
                    }

                    if purchases.products.isEmpty && !purchases.isLoading {
                        ContentUnavailableView(
                            copy("购买选项暂不可用", "Purchase options are unavailable"),
                            systemImage: "cart.badge.questionmark",
                            description: Text(copy("请检查网络后重试；图鉴已开放内容与离线问答不受影响。", "Check your connection and try again. Free catalog content and offline answers remain available."))
                        )
                        Button {
                            Task { await purchases.retryProducts() }
                        } label: {
                            Label(copy("重新加载购买选项", "Reload purchase options"), systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("purchase-retry-products")
                    }

                    Button {
                        Task { await purchases.restore() }
                    } label: {
                        if purchases.isRestoring {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Label(copy("恢复购买", "Restore Purchases"), systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(purchases.isRestoring || purchases.isLoading)
                    .accessibilityIdentifier("purchase-restore")

                    Text(paymentDisclosure)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("purchase-one-time-disclosure")

                    purchasePolicyLinks

                    if let notice = purchases.notice {
                        noticeLabel(notice)
                            .font(.footnote)
                            .accessibilityIdentifier("purchase-notice")
                    }
                }
                .padding(24)
            }
            .background(AppTheme.paper)
            .navigationTitle(copy("昆虫世界会员", "Insect World Membership"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(copy("稍后再说", "Not now")) { dismiss() }
                }
            }
        }
        .task { await purchases.start() }
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch activePaywall {
            case .catalog:
                benefit(copy("全部 3D 昆虫标本", "All 3D insect specimens"), "cube.transparent")
                benefit(copy("逐步讲解、测验与对照观察", "Step-by-step lessons, quizzes, and comparison"), "checkmark.seal")
                benefit(copy("一次购买，永久可用", "One purchase, permanent access"), "infinity")
            case .ai:
                benefit(copy("在线 AI 图鉴讲解", "Online catalog-grounded AI explanations"), "sparkles")
                benefit(copy("每月 600 次，单小时最多 20 次", "600 questions per month, up to 20 per hour"), "gauge")
                benefit(copy("在同一 Apple 账户的设备间恢复", "Restores on devices using the same Apple Account"), "iphone.and.arrow.forward")
            }
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func benefit(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(AppTheme.ink)
    }

    private func productCard(_ product: Product) -> some View {
        Button {
            Task { await purchases.purchase(productID: product.id) }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(product.id == InsectWorldProductID.catalogLifetime ? copy("购买终身版", "Buy Lifetime Access") : product.displayName).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                    Text(product.id == InsectWorldProductID.catalogLifetime ? copy("完整图鉴，一次购买", "Full catalog, one-time purchase") : product.description).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                    if let subscriptionTerm = subscriptionTerm(for: product.id) {
                        Text(subscriptionTerm)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if purchases.purchasingProductID == product.id {
                    ProgressView()
                } else {
                    Text(product.displayPrice).font(.headline.weight(.bold)).foregroundStyle(AppTheme.bronze)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(AppTheme.bronze.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(purchases.isLoading || purchases.purchasingProductID != nil)
        .accessibilityIdentifier("purchase-\(product.id)")
    }

    private var purchasePolicyLinks: some View {
        VStack(spacing: 10) {
            Link(destination: URL(string: "https://insect-world.xinghebit.com/privacy/")!) {
                Label(copy("隐私政策", "Privacy Policy"), systemImage: "hand.raised")
            }
            .accessibilityIdentifier("purchase-privacy-policy")

            Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                Label(copy("服务条款（EULA）", "Terms of Use (EULA)"), systemImage: "doc.text")
            }
            .accessibilityIdentifier("purchase-terms-of-use")
        }
        .font(.footnote.weight(.semibold))
        .tint(AppTheme.bronze)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var paymentDisclosure: String {
        if InsectWorldReleaseFeatures.aiSubscriptionsEnabled && activePaywall == .ai {
            return copy(
                "付款将由 Apple 处理。自动续订订阅会在当前周期结束前 24 小时内续费，除非你在 Apple 账户设置中取消。",
                "Payment is handled by Apple. An auto-renewable subscription renews within 24 hours before the end of the current period unless cancelled in Apple Account settings."
            )
        }
        return copy(
            "付款将由 Apple 处理。这是一项一次性购买；购买后可在同一 Apple 账户的设备上使用“恢复购买”恢复。",
            "Payment is handled by Apple. This is a one-time purchase; use Restore Purchases on devices signed in with the same Apple Account."
        )
    }

    private func subscriptionTerm(for productID: String) -> String? {
        switch productID {
        case InsectWorldProductID.aiMonthly:
            copy("1 个月，自动续订", "1 month, auto-renewable")
        case InsectWorldProductID.aiYearly:
            copy("1 年，自动续订", "1 year, auto-renewable")
        default:
            nil
        }
    }
}
