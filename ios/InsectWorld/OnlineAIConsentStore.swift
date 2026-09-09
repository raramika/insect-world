import Foundation
import Observation

/// Keeps the user's explicit, on-device choice for sending an Ask request to the online AI service.
@MainActor
@Observable
final class OnlineAIConsentStore {
    private let defaults: UserDefaults
    private let consentKey = "onlineAIConsent.v1"

    private(set) var hasConsented: Bool

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasConsented = defaults.bool(forKey: consentKey)
    }

    func grant() {
        hasConsented = true
        defaults.set(true, forKey: consentKey)
    }

    func withdraw() {
        hasConsented = false
        defaults.removeObject(forKey: consentKey)
    }
}
