import SwiftUI
import WidgetKit

struct DailySpecimenEntry: TimelineEntry {
    let date: Date
    let id: String
    let name: String
    let latin: String
}

struct DailySpecimenProvider: TimelineProvider {
    private struct Catalog: Decodable {
        struct Specimen: Decodable {
            let id: String
            let name: String
            let latin: String
        }
        let insects: [Specimen]
    }

    func placeholder(in context: Context) -> DailySpecimenEntry { entry(for: .now) }

    func getSnapshot(in context: Context, completion: @escaping (DailySpecimenEntry) -> Void) {
        completion(entry(for: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailySpecimenEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let next = calendar.nextDate(after: now, matching: DateComponents(hour: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry(for: now)], policy: .after(next)))
    }

    private func entry(for date: Date) -> DailySpecimenEntry {
        let preferred = Bundle.main.preferredLocalizations.first ?? "en"
        let language = switch preferred {
        case "zh-Hans": "zh"
        case "zh-Hant", "ja", "ko", "es", "ar": preferred
        default: "en"
        }
        let id = DailySpecimenRotation.id(for: date)
        let specimen = Bundle.main.url(forResource: "catalog.\(language)", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(Catalog.self, from: $0) }?
            .insects.first { $0.id == id }
        let name = Bundle.main.localizedString(forKey: "specimen.\(id)",
                                               value: specimen?.name, table: nil)
        return DailySpecimenEntry(date: date, id: id, name: name,
                                  latin: specimen?.latin ?? "")
    }
}

@main
struct DailySpecimenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailySpecimen", provider: DailySpecimenProvider()) { entry in
            VStack(alignment: .leading, spacing: 5) {
                Label("Daily observation", systemImage: "ladybug.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(entry.name)
                    .font(.headline)
                    .lineLimit(2)
                Text(entry.latin)
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(.fill.tertiary, for: .widget)
            .widgetURL(URL(string: "insect-world://specimen/\(entry.id)"))
        }
        .configurationDisplayName("Daily observation")
        .description("Open a free insect specimen every day.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
