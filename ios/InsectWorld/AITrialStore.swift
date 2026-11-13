import Foundation
import Observation
import Security

/// Free online-AI trial for users without AI Pro.
///
/// The server owns the real count (keyed by a SHA-256 of the install ID); this store only
/// remembers the last number the server reported so the Ask screen can show it offline.
/// The install ID is a random UUID kept in the Keychain on this device only, so deleting
/// and reinstalling the app does not hand out a fresh trial.
@MainActor
@Observable
final class AITrialStore {
    /// Matches the server default (AI_TRIAL_LIMIT). Shown until the server reports a count.
    static let allowance = 5

    private let defaults: UserDefaults
    private let remainingKey = "aiTrialRemaining.v1"
    @ObservationIgnored private let loadInstallID: () -> String
    @ObservationIgnored private var cachedInstallID: String?

    private(set) var remaining: Int

    init(defaults: UserDefaults = .standard, installID: @escaping () -> String = AITrialInstallID.value) {
        self.defaults = defaults
        loadInstallID = installID
        remaining = defaults.object(forKey: remainingKey) == nil
            ? Self.allowance
            : max(0, defaults.integer(forKey: remainingKey))
    }

    var isAvailable: Bool { InsectWorldReleaseFeatures.aiSubscriptionsEnabled && remaining > 0 }

    var installID: String {
        if let cachedInstallID { return cachedInstallID }
        let value = loadInstallID()
        cachedInstallID = value
        return value
    }

    func record(remaining newValue: Int) {
        remaining = max(0, newValue)
        defaults.set(remaining, forKey: remainingKey)
    }

    func markExhausted() { record(remaining: 0) }
}

enum AITrialInstallID {
    private static let service = "com.xinghebit.insectworld.ai-trial"
    private static let account = "install-id"
    private static let fallbackKey = "aiTrialInstallID.v1"

    static func value() -> String {
        if let stored = read() { return stored }
        let created = UUID().uuidString.lowercased()
        if save(created) { return created }
        // Keychain unavailable: keep the trial usable with a per-install ID instead.
        if let fallback = UserDefaults.standard.string(forKey: fallbackKey) { return fallback }
        UserDefaults.standard.set(created, forKey: fallbackKey)
        return created
    }

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    private static func read() -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8),
              UUID(uuidString: value) != nil else { return nil }
        return value
    }

    private static func save(_ value: String) -> Bool {
        var query = baseQuery
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }
}
