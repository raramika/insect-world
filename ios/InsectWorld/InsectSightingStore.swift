import Foundation
import Observation

/// 观察时的天气。只取田野记录里常用、一眼能选的几档；不记就留空。
enum SightingWeather: String, Codable, CaseIterable, Identifiable {
    case sunny, partlyCloudy, overcast, rain, fog, snow, windy

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .sunny: "sun.max"
        case .partlyCloudy: "cloud.sun"
        case .overcast: "cloud"
        case .rain: "cloud.rain"
        case .fog: "cloud.fog"
        case .snow: "snowflake"
        case .windy: "wind"
        }
    }

    func title(language: AppLanguage = AppStrings.language) -> String {
        let copy: (String, String) -> String = { AppStrings.text($0, $1, language: language) }
        return switch self {
        case .sunny: copy("晴", "Sunny")
        case .partlyCloudy: copy("多云", "Partly cloudy")
        case .overcast: copy("阴", "Overcast")
        case .rain: copy("雨", "Rain")
        case .fog: copy("雾", "Fog")
        case .snow: copy("雪", "Snow")
        case .windy: copy("大风", "Windy")
        }
    }
}

/// 一次带日期的实地观察。一个物种可以有很多次 —— 同一只虫在不同季节、地点、天气下
/// 看到的东西不一样，原先每个物种只有一条笔记，只能把所有观察挤在一段文字里。
struct InsectSighting: Codable, Identifiable, Hashable {
    let id: UUID
    let speciesID: String
    var observedAt: Date
    var place: String
    var weather: SightingWeather?
    var note: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        speciesID: String,
        observedAt: Date = .now,
        place: String = "",
        weather: SightingWeather? = nil,
        note: String = "",
        createdAt: Date = .now
    ) {
        self.id = id
        self.speciesID = speciesID
        self.observedAt = observedAt
        self.place = place
        self.weather = weather
        self.note = note
        self.createdAt = createdAt
    }

    /// 地点、天气、笔记都没填：只有一个时间戳的记录没有保存的意义
    var isEmpty: Bool {
        place.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && weather == nil
            && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// 观察记录的单一数据源，只存本机。照片仍由 InsectFieldPhotoStore 管理，
/// 通过照片上的 sightingID 归到某一次观察下。
@MainActor
@Observable
final class InsectSightingStore {
    static let storageKey = "insectSightings.v1"
    private let defaults: UserDefaults
    private(set) var sightings: [InsectSighting] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sightings = ResilientStorage.loadArray(InsectSighting.self, key: Self.storageKey, defaults: defaults)
    }

    /// 某个物种的观察，最近观察的排在最前
    func sightings(for speciesID: String) -> [InsectSighting] {
        sightings.filter { $0.speciesID == speciesID }.sorted { $0.observedAt > $1.observedAt }
    }

    func sighting(id: UUID) -> InsectSighting? {
        sightings.first { $0.id == id }
    }

    var speciesIDs: Set<String> { Set(sightings.map(\.speciesID)) }

    /// 新增或更新。没有任何内容的记录不保存（已存在的则删掉），免得列表里出现空条目。
    /// `hasPhotos`：只拍了照、没写字的观察同样值得留下。
    func save(_ sighting: InsectSighting, hasPhotos: Bool = false) {
        let index = sightings.firstIndex { $0.id == sighting.id }
        if sighting.isEmpty && !hasPhotos {
            if let index { sightings.remove(at: index) }
        } else if let index {
            sightings[index] = sighting
        } else {
            sightings.append(sighting)
        }
        persist()
    }

    func remove(id: UUID) {
        guard let index = sightings.firstIndex(where: { $0.id == id }) else { return }
        sightings.remove(at: index)
        persist()
    }

    /// 导出用的 Markdown 片段：按物种分组、组内按时间倒序。没有记录时返回 nil。
    func markdown(
        nameForSpeciesID: (String) -> String?,
        photoCount: (UUID) -> Int,
        language: AppLanguage,
        speciesFilter: String? = nil
    ) -> String? {
        let included = speciesFilter.map { id in sightings.filter { $0.speciesID == id } } ?? sightings
        guard !included.isEmpty else { return nil }
        let copy: (String, String) -> String = { AppStrings.text($0, $1, language: language) }
        let separator = language.resolved.usesChineseCatalog ? "：" : ": "
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.resolved.usesChineseCatalog ? "zh_CN" : "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"

        var lines: [String] = []
        let grouped = Dictionary(grouping: included, by: \.speciesID)
        let order = grouped.keys.sorted { a, b in
            (grouped[a]?.map(\.observedAt).max() ?? .distantPast) > (grouped[b]?.map(\.observedAt).max() ?? .distantPast)
        }
        for speciesID in order {
            lines.append("### \(nameForSpeciesID(speciesID) ?? speciesID)")
            lines.append("")
            for sighting in sightings(for: speciesID) {
                var heading = "- " + formatter.string(from: sighting.observedAt)
                let place = sighting.place.trimmingCharacters(in: .whitespacesAndNewlines)
                if !place.isEmpty { heading += " · " + place }
                if let weather = sighting.weather { heading += " · " + weather.title(language: language) }
                let photos = photoCount(sighting.id)
                if photos > 0 { heading += " · " + copy("照片 \(photos) 张", "\(photos) photo\(photos == 1 ? "" : "s")") }
                lines.append(heading)
                let note = sighting.note.trimmingCharacters(in: .whitespacesAndNewlines)
                if !note.isEmpty {
                    lines.append("  - " + copy("记录", "Notes") + separator + note.replacingOccurrences(of: "\n", with: "\n    "))
                }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(sightings) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
