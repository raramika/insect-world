import Foundation
import Observation

/// 用户明确收藏的标本，离线保存且不与田野笔记混用。
@MainActor
@Observable
final class InsectFavoritesStore {
    private let defaults: UserDefaults
    private let storageKey = "insectFavoriteSpecies.v1"
    private(set) var speciesIDs: Set<String> = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        speciesIDs = Set(defaults.stringArray(forKey: storageKey) ?? [])
    }

    func contains(_ speciesID: String) -> Bool { speciesIDs.contains(speciesID) }

    func toggle(_ speciesID: String) {
        if !speciesIDs.insert(speciesID).inserted { speciesIDs.remove(speciesID) }
        defaults.set(speciesIDs.sorted(), forKey: storageKey)
    }
}
