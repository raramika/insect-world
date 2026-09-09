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

    @ObservationIgnored private var updatesTask: Task<Void, Never>?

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
        await loadProducts()
        await refreshEntitlements()
    }

    func loadProducts(force: Bool = false) async {
        guard !isLoading, force || products.isEmpty else { return }
        isLoading = true
        purchaseError = nil
        defer { isLoading = false }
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
        if products[productID] == nil { await loadProducts(force: true) }
        guard let product = products[productID] else {
            purchaseError = PurchaseStoreError.productUnavailable(productID)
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
            case .pending, .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = error
        }
    }

    func restore() async {
        purchaseError = nil
        isRestoring = true
        defer { isRestoring = false }
        do {
            if products.isEmpty { await loadProducts() }
            try await AppStore.sync()
            await refreshEntitlements()
        } catch {
            purchaseError = error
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
