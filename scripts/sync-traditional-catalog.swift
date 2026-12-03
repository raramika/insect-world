import Foundation

// Update only the requested entries; preserve hand-edited existing translations.
let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 3 else {
    fatalError("Usage: swift scripts/sync-traditional-catalog.swift source.json target.json id [id...]")
}
let source = URL(fileURLWithPath: arguments[0])
let target = URL(fileURLWithPath: arguments[1])
let ids = Set(arguments.dropFirst(2))

func read(_ url: URL) throws -> [String: Any] {
    guard let value = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any] else {
        throw CocoaError(.fileReadCorruptFile)
    }
    return value
}

let structuralKeys: Set<String> = ["id", "anchor", "order", "tone", "icon", "accent", "latin", "pinyin", "photoURL", "metamorphosis"]
func translate(_ value: Any, key: String = "") -> Any {
    if structuralKeys.contains(key) { return value }
    if let text = value as? String {
        return text.applyingTransform(StringTransform("Hans-Hant"), reverse: false) ?? text
    }
    if let values = value as? [Any] { return values.map { translate($0) } }
    if let object = value as? [String: Any] {
        return Dictionary(uniqueKeysWithValues: object.map { ($0.key, translate($0.value, key: $0.key)) })
    }
    return value
}

let original = try read(source)
var localized = try read(target)
let originalSpecies = original["insects"] as! [[String: Any]]
let originalGuides = original["guides"] as! [String: Any]
var guides = localized["guides"] as! [String: Any]
let previous = Dictionary(uniqueKeysWithValues: (localized["insects"] as! [[String: Any]]).map { ($0["id"] as! String, $0) })
guard ids.isSubset(of: Set(originalSpecies.map { $0["id"] as! String })) else {
    fatalError("Unknown specimen ID")
}
localized["insects"] = originalSpecies.map { specimen -> [String: Any] in
    let id = specimen["id"] as! String
    guard ids.contains(id) else {
        guard let existing = previous[id] else { fatalError("Missing translation for \(id)") }
        return existing
    }
    guard let guide = originalGuides[id] else { fatalError("Missing guide for \(id)") }
    guides[id] = translate(guide)
    return translate(specimen) as! [String: Any]
}
localized["guides"] = guides
try JSONSerialization.data(withJSONObject: localized, options: [.sortedKeys, .withoutEscapingSlashes]).write(to: target, options: .atomic)
