import Foundation
import StoreKit
import UIKit

@MainActor
final class SubscriptionManager: ObservableObject {
    static let monthlyProductID = "com.rooomtech.rooomdo.premium.monthly"
    static let freeVoiceLimit = 5

    @Published private(set) var product: Product?
    @Published private(set) var hasPremium = false
    @Published private(set) var isLoading = false
    @Published private(set) var freeVoiceUses = 0
    @Published private(set) var isEligibleForIntroOffer = false
    @Published var errorMessage: String?

    private var updatesTask: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        loadUsage()
        updatesTask = observeTransactionUpdates()
        Task { await refresh() }
    }

    deinit {
        updatesTask?.cancel()
    }

    var canUseVoice: Bool {
        hasPremium || freeVoiceUses < Self.freeVoiceLimit
    }

    var remainingFreeVoiceUses: Int {
        max(Self.freeVoiceLimit - freeVoiceUses, 0)
    }

    var priceText: String {
        product.map { "\($0.displayPrice)／月" } ?? "¥500／月"
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        do {
            product = try await Product.products(for: [Self.monthlyProductID]).first
            if let subscription = product?.subscription {
                isEligibleForIntroOffer = await subscription.isEligibleForIntroOffer
            }
        } catch {
            errorMessage = "課金情報を取得できませんでした。"
        }
        await refreshEntitlements()
    }

    func purchase() async -> Bool {
        guard let product else {
            errorMessage = "購入情報を読み込めません。通信環境をご確認ください。"
            return false
        }
        isLoading = true
        defer { isLoading = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try verified(verification)
                await transaction.finish()
                await refreshEntitlements()
                return hasPremium
            case .pending:
                errorMessage = "購入の承認待ちです。"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = "購入を完了できませんでした。"
        }
        return false
    }

    func restore() async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
        } catch {
            errorMessage = "購入履歴を復元できませんでした。"
        }
    }

    func showManageSubscriptions() async {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first else { return }
        do {
            try await AppStore.showManageSubscriptions(in: scene)
        } catch {
            errorMessage = "サブスクリプション管理を開けませんでした。"
        }
    }

    func recordVoiceUse() {
        guard !hasPremium else { return }
        loadUsage()
        freeVoiceUses += 1
        defaults.set(freeVoiceUses, forKey: usageKey)
    }

    private func refreshEntitlements() async {
        var premium = false
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? verified(result),
                  transaction.productID == Self.monthlyProductID,
                  transaction.revocationDate == nil else { continue }
            if transaction.expirationDate.map({ $0 > Date() }) ?? true {
                premium = true
            }
        }
        hasPremium = premium
    }

    private func observeTransactionUpdates() -> Task<Void, Never> {
        Task { [weak self] in
            for await result in Transaction.updates {
                guard let self, let transaction = try? self.verified(result) else { continue }
                await transaction.finish()
                await self.refreshEntitlements()
            }
        }
    }

    private func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let value): value
        case .unverified:
            throw StoreError.failedVerification
        }
    }

    private var monthKey: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM"
        return formatter.string(from: Date())
    }

    private var usageKey: String { "voiceUses.\(monthKey)" }

    private func loadUsage() {
        freeVoiceUses = defaults.integer(forKey: usageKey)
    }

    private enum StoreError: Error {
        case failedVerification
    }
}
