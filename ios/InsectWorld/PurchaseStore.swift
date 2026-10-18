import Foundation
import Observation
import StoreKit

enum PurchaseStoreError: LocalizedError {
    case productUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .productUnavailable(let productID):
            "StoreKit product is unavailable: \(productID)"
        }
    }
}

/// 付费墙上要告诉用户的结果。原先只有一种「购买暂未完成」：家长审批中（Ask to Buy）
/// 什么都不说，恢复时没有可恢复的购买也什么都不说，连不上 App Store 却说成购买失败。
enum PurchaseNotice: Equatable {
    case pendingApproval
    case restored
    case nothingToRestore
    case storeUnavailable
    case purchaseFailed
}

@MainActor
@Observable
final class PurchaseStore {
    private(set) var products: [String: Product] = [:]
    private(set) var isCatalogUnlocked = false
    private(set) var hasAIPro = false
    private(set) var isLoading = false
    private(set) var isRestoring = false
    private(set) var purchasingProductID: String?
    private(set) var productLoadFailed = false
    private(set) var purchaseError: Error?
    private(set) var notice: PurchaseNotice?
    /// 本地的购买记录至少读过一次。在此之前 isCatalogUnlocked 还是默认的 false，
    /// 不能据此判定「没买」去弹付费墙。
    private(set) var hasLoadedEntitlements = false

    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    @ObservationIgnored private var entitlementWaiters: [CheckedContinuation<Void, Never>] = []
    /// 每次读完购买记录后调用（首次加载、购买、恢复、退款撤销都会走到这里）
    @ObservationIgnored var onEntitlementsChanged: (() -> Void)?

    deinit { updatesTask?.cancel() }

    func start() async {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard case .verified(let transaction) = update else { continue }
                await transaction.finish()
                await self?.refreshEntitlements()
            }
        }
        // 先读本地购买记录、后拉商品：currentEntitlements 不需要网络，loadProducts 需要。
        // 原先顺序相反，冷启动断网或网慢时，已经买过的用户要等网络请求结束才解锁，
        // 期间点标本只会弹付费墙。
        await refreshEntitlements()
        await loadProducts()
    }

    /// 等第一次读完购买记录。已经读过就立即返回。
    func waitForEntitlements() async {
        guard !hasLoadedEntitlements else { return }
        await withCheckedContinuation { entitlementWaiters.append($0) }
    }

    func loadProducts(force: Bool = false) async {
        guard !isLoading, force || products.isEmpty else { return }
        isLoading = true
        purchaseError = nil
        defer { isLoading = false }
        defer { if productLoadFailed { notice = .storeUnavailable } }
        do {
            let fetched = try await Product.products(for: InsectWorldProductID.all)
            products = Dictionary(uniqueKeysWithValues: fetched.map { ($0.id, $0) })
            productLoadFailed = fetched.isEmpty
            if fetched.isEmpty {
                purchaseError = PurchaseStoreError.productUnavailable("all")
            }
        } catch {
            productLoadFailed = true
            purchaseError = error
        }
    }

    func retryProducts() async { await loadProducts(force: true) }

    func purchase(productID: String) async {
        purchaseError = nil
        notice = nil
        if products[productID] == nil { await loadProducts(force: true) }
        guard let product = products[productID] else {
            purchaseError = PurchaseStoreError.productUnavailable(productID)
            notice = .storeUnavailable
            return
        }
        purchasingProductID = productID
        defer { purchasingProductID = nil }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refreshEntitlements()
            case .success(.unverified(_, let error)):
                purchaseError = error
                notice = .purchaseFailed
            case .pending:
                notice = .pendingApproval
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = error
            notice = .purchaseFailed
        }
    }

    func restore() async {
        purchaseError = nil
        notice = nil
        isRestoring = true
        defer { isRestoring = false }
        do {
            if products.isEmpty { await loadProducts() }
            try await AppStore.sync()
            await refreshEntitlements()
            notice = isCatalogUnlocked ? .restored : .nothingToRestore
        } catch {
            purchaseError = error
            notice = .purchaseFailed
        }
    }

    func refreshEntitlements() async {
        var catalogUnlocked = false
        var aiPro = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            if InsectWorldProductID.catalogProducts.contains(transaction.productID) { catalogUnlocked = true }
            if InsectWorldProductID.aiProducts.contains(transaction.productID) { aiPro = true }
        }
        isCatalogUnlocked = catalogUnlocked
        hasAIPro = aiPro
        if !hasLoadedEntitlements {
            hasLoadedEntitlements = true
            let waiters = entitlementWaiters
            entitlementWaiters = []
            waiters.forEach { $0.resume() }
        }
        // 放在置位之后：回调里要能把这次当作「已读过」来处理
        onEntitlementsChanged?()
    }

    /// The server verifies this Apple-signed transaction before serving paid online AI.
    /// No transaction identifier or entitlement is persisted by the app for this purpose.
    func activeAIEntitlementJWS() async -> String? {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil,
                  InsectWorldProductID.aiProducts.contains(transaction.productID),
                  transaction.expirationDate.map({ $0 > .now }) ?? false else {
                continue
            }
            return result.jwsRepresentation
        }
        return nil
    }

    func canOpen(speciesID: String) -> Bool {
        isCatalogUnlocked || !PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: speciesID)
    }
}
