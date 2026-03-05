import Foundation
import StoreKit

// MARK: - Subscription Plan

enum SubscriptionPlan: String, CaseIterable, Identifiable {
    case free = "free"
    case monthly = "com.bobreilly.openclaw.pro.monthly"
    case yearly = "com.bobreilly.openclaw.pro.yearly"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .free: return "Free"
        case .monthly: return "Pro Monthly"
        case .yearly: return "Pro Yearly"
        }
    }

    var isPro: Bool {
        self != .free
    }

    static var productIdentifiers: Set<String> {
        Set([SubscriptionPlan.monthly.rawValue, SubscriptionPlan.yearly.rawValue])
    }
}

// MARK: - Subscription Manager

@MainActor
@Observable
final class SubscriptionManager {

    // MARK: - Published State

    private(set) var products: [Product] = []
    private(set) var purchasedProductIDs: Set<String> = []
    private(set) var currentPlan: SubscriptionPlan = .free
    private(set) var isLoading: Bool = false
    private(set) var error: String?

    // Transaction listener task
    private var updateListenerTask: Task<Void, Never>?

    // MARK: - Computed Properties

    var hasProAccess: Bool {
        currentPlan.isPro
    }

    var monthlyProduct: Product? {
        products.first { $0.id == SubscriptionPlan.monthly.rawValue }
    }

    var yearlyProduct: Product? {
        products.first { $0.id == SubscriptionPlan.yearly.rawValue }
    }

    var yearlySavingsPercentage: Int? {
        guard let monthly = monthlyProduct,
              let yearly = yearlyProduct else { return nil }

        let monthlyYearCost = monthly.price * 12
        let savings = ((monthlyYearCost - yearly.price) / monthlyYearCost) * 100
        return NSDecimalNumber(decimal: savings).intValue
    }

    // MARK: - Initialization

    init() {
        updateListenerTask = listenForTransactions()

        Task {
            await loadProducts()
            await checkEntitlements()
        }
    }

    // MARK: - Load Products

    func loadProducts() async {
        isLoading = true
        error = nil

        do {
            let storeProducts = try await Product.products(for: SubscriptionPlan.productIdentifiers)
            products = storeProducts.sorted { $0.price < $1.price }
        } catch {
            self.error = "Failed to load products: \(error.localizedDescription)"
        }

        isLoading = false
    }

    // MARK: - Purchase

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        isLoading = true
        error = nil

        do {
            let result = try await product.purchase()

            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await checkEntitlements()
                isLoading = false
                return true

            case .userCancelled:
                isLoading = false
                return false

            case .pending:
                error = "Purchase is pending approval"
                isLoading = false
                return false

            @unknown default:
                error = "Unknown purchase result"
                isLoading = false
                return false
            }
        } catch {
            self.error = "Purchase failed: \(error.localizedDescription)"
            isLoading = false
            return false
        }
    }

    // MARK: - Restore Purchases

    func restorePurchases() async {
        isLoading = true
        error = nil

        do {
            try await AppStore.sync()
            await checkEntitlements()
        } catch {
            self.error = "Failed to restore purchases: \(error.localizedDescription)"
        }

        isLoading = false
    }

    // MARK: - Check Entitlements

    func checkEntitlements() async {
        var purchasedIDs: Set<String> = []

        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)

                if transaction.revocationDate == nil {
                    purchasedIDs.insert(transaction.productID)
                }
            } catch {
                continue
            }
        }

        purchasedProductIDs = purchasedIDs
        updateCurrentPlan()
    }

    // MARK: - Manage Subscription

    func showManageSubscriptions() async {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            return
        }

        do {
            try await AppStore.showManageSubscriptions(in: windowScene)
        } catch {
            self.error = "Unable to open subscription management"
        }
    }

    // MARK: - Private Methods

    private func listenForTransactions() -> Task<Void, Never> {
        Task { [weak self] in
            for await result in Transaction.updates {
                guard let self = self else { return }

                switch result {
                case .unverified:
                    continue
                case .verified(let transaction):
                    await transaction.finish()
                    await self.checkEntitlements()
                }
            }
        }
    }

    private nonisolated func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.verificationFailed
        case .verified(let safe):
            return safe
        }
    }

    private func updateCurrentPlan() {
        if purchasedProductIDs.contains(SubscriptionPlan.yearly.rawValue) {
            currentPlan = .yearly
        } else if purchasedProductIDs.contains(SubscriptionPlan.monthly.rawValue) {
            currentPlan = .monthly
        } else {
            currentPlan = .free
        }
    }
}

// MARK: - Store Error

enum StoreError: LocalizedError {
    case verificationFailed
    case productNotFound
    case purchaseFailed

    var errorDescription: String? {
        switch self {
        case .verificationFailed:
            return "Transaction verification failed"
        case .productNotFound:
            return "Product not found"
        case .purchaseFailed:
            return "Purchase failed"
        }
    }
}
