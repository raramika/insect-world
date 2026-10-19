import Foundation

/// 「收集册」与「我的观察」时间线的统计，纯数据，便于单测。
///
/// 收集的标准是「在野外记过一次观察」—— 不是打开过 3D 标本、也不是写过总笔记。
/// 收集册的意义在于鼓励出门去看真虫，而不是在屏幕上翻页。
struct ObservationCollection {
    struct OrderProgress: Identifiable, Equatable {
        let order: String
        let collected: Int
        let total: Int
        var id: String { order }
    }

    struct MonthGroup: Identifiable, Equatable {
        /// 该月第一天（本地日历）
        let month: Date
        let sightings: [InsectSighting]
        var id: Date { month }
    }

    let collectedSpeciesIDs: Set<String>
    let total: Int
    let orders: [OrderProgress]
    /// 最近的月份在前，组内最近的观察在前
    let timeline: [MonthGroup]
    /// 1…12 月各自见过的物种（跨年份合并），用于季节日历
    let speciesByMonth: [Int: Set<String>]

    init(sightings: [InsectSighting], species: [(id: String, order: String)], calendar: Calendar = .current) {
        let known = Set(species.map(\.id))
        let valid = sightings.filter { known.contains($0.speciesID) }
        collectedSpeciesIDs = Set(valid.map(\.speciesID))
        total = species.count

        // 目的顺序沿用图鉴里的顺序；只列出图鉴里存在的目
        var orderKeys: [String] = []
        for item in species where !orderKeys.contains(item.order) { orderKeys.append(item.order) }
        let collected = collectedSpeciesIDs
        orders = orderKeys.map { order in
            let members = species.filter { $0.order == order }
            return OrderProgress(
                order: order,
                collected: members.filter { collected.contains($0.id) }.count,
                total: members.count
            )
        }

        let byMonth = Dictionary(grouping: valid) { sighting in
            calendar.date(from: calendar.dateComponents([.year, .month], from: sighting.observedAt)) ?? sighting.observedAt
        }
        timeline = byMonth.keys.sorted(by: >).map { month in
            MonthGroup(month: month, sightings: (byMonth[month] ?? []).sorted { $0.observedAt > $1.observedAt })
        }

        var months: [Int: Set<String>] = [:]
        for sighting in valid {
            let month = calendar.component(.month, from: sighting.observedAt)
            months[month, default: []].insert(sighting.speciesID)
        }
        speciesByMonth = months
    }

    var collectedCount: Int { collectedSpeciesIDs.count }
    var fraction: Double { total == 0 ? 0 : Double(collectedCount) / Double(total) }
}
