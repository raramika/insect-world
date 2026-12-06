import Foundation

/// Decides when to show the system App Store rating prompt.
///
/// Callers record a positive moment (here: saving a new field sighting) and ask iOS for a review
/// only when `recordPositiveMoment()` returns `true`. The first ask needs at
/// least 3 positive moments and 2 days since the app was first opened. After
/// that it asks at most once per app version and at most every 120 days.
/// iOS still decides whether the prompt actually appears.
@MainActor
final class ReviewPromptService {
    static let shared = ReviewPromptService()

    static let minimumPositiveMoments = 3
    static let minimumDaysSinceFirstLaunch = 2.0
    static let minimumDaysBetweenRequests = 120.0

    enum Keys {
        static let firstLaunchDate = "insectworld.review.firstLaunchDate"
        static let positiveMoments = "insectworld.review.positiveMoments"
        static let lastRequestedVersion = "insectworld.review.lastRequestedVersion"
        static let lastRequestedDate = "insectworld.review.lastRequestedDate"
    }

    private let defaults: UserDefaults
    private let appVersion: String
    private let now: () -> Date

    init(
        defaults: UserDefaults = .standard,
        appVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.appVersion = appVersion
        self.now = now
        registerFirstLaunchIfNeeded()
    }

    /// Call at launch so the 2-day rule counts from the first open. It never asks.
    func registerFirstLaunchIfNeeded() {
        guard defaults.object(forKey: Keys.firstLaunchDate) == nil else { return }
        defaults.set(now(), forKey: Keys.firstLaunchDate)
    }

    /// Records a positive moment. Returns `true` when the caller should ask for
    /// a review now; the ask is then counted as made.
    @discardableResult
    func recordPositiveMoment() -> Bool {
        let count = defaults.integer(forKey: Keys.positiveMoments) + 1
        defaults.set(count, forKey: Keys.positiveMoments)
        guard count >= Self.minimumPositiveMoments, isDue else { return false }
        defaults.set(appVersion, forKey: Keys.lastRequestedVersion)
        defaults.set(now(), forKey: Keys.lastRequestedDate)
        return true
    }

    private var isDue: Bool {
        let current = now()
        guard let firstLaunch = defaults.object(forKey: Keys.firstLaunchDate) as? Date,
              current.timeIntervalSince(firstLaunch) >= Self.minimumDaysSinceFirstLaunch * 86_400 else {
            return false
        }
        guard defaults.string(forKey: Keys.lastRequestedVersion) != appVersion else { return false }
        guard let last = defaults.object(forKey: Keys.lastRequestedDate) as? Date else { return true }
        return current.timeIntervalSince(last) >= Self.minimumDaysBetweenRequests * 86_400
    }
}
