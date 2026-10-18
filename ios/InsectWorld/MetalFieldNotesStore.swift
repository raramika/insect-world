import Foundation
import Observation

struct MetalFieldNote: Codable, Identifiable, Hashable {
    let speciesID: String
    var text: String
    var updatedAt: Date

    var id: String { speciesID }
}

/// 原生田野笔记的单一数据源。保留更新时间以便跨物种回看时优先呈现最近观察。
@MainActor
@Observable
final class MetalFieldNotesStore {
    private static let storageKey = "metal-field-notes.v1"
    private let defaults: UserDefaults
    private(set) var notes: [String: MetalFieldNote] = [:]
    @ObservationIgnored private var persistTask: Task<Void, Never>?

    deinit { persistTask?.cancel() }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.storageKey),
              let saved = try? JSONDecoder().decode([String: MetalFieldNote].self, from: data) else { return }
        notes = saved
    }

    var entries: [MetalFieldNote] {
        notes.values.sorted { $0.updatedAt > $1.updatedAt }
    }

    func text(for speciesID: String) -> String {
        notes[speciesID]?.text ?? ""
    }

    func contains(_ speciesID: String) -> Bool {
        notes[speciesID] != nil
    }

    func write(_ rawText: String, for speciesID: String, persistImmediately: Bool = true) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            notes.removeValue(forKey: speciesID)
        } else {
            notes[speciesID] = MetalFieldNote(speciesID: speciesID, text: text, updatedAt: .now)
        }
        persistImmediately ? persistNow() : schedulePersist()
    }

    /// 编辑框专用：原样保存正在输入的文字，只用去掉首尾空白后的结果判断是否为空。
    ///
    /// 不能复用 `write`：它每次都 trim，而 TextEditor 的绑定会把 trim 后的值立刻读回去，
    /// 于是行尾的空格、回车一敲就没（"hello world" 变成 "helloworld"），中日韩输入法
    /// 的组字过程也会被打断。首尾空白在导出时再统一去掉。
    func edit(_ rawText: String, for speciesID: String) {
        if rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            notes.removeValue(forKey: speciesID)
        } else {
            notes[speciesID] = MetalFieldNote(speciesID: speciesID, text: rawText, updatedAt: .now)
        }
        schedulePersist()
    }

    func clear(speciesID: String) {
        guard notes.removeValue(forKey: speciesID) != nil else { return }
        persistNow()
    }

    /// Templates remain plain text so they work with the existing editor,
    /// Markdown export, local storage, and every language fallback.
    func appendTemplate(_ template: String, for speciesID: String) {
        let current = text(for: speciesID).trimmingCharacters(in: .whitespacesAndNewlines)
        let addition = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !addition.isEmpty else { return }
        write(current.isEmpty ? addition : "\(current)\n\n\(addition)", for: speciesID, persistImmediately: false)
    }

    func flush() { persistNow() }

    /// 与网页端相同的可移植 Markdown 格式；没有名称映射时安全回退到物种 ID。
    func exportMarkdown(
        nameForSpeciesID: (String) -> String?,
        language: MetalInsectCatalog.Language = .preferred
    ) -> String {
        let copy: (String, String) -> String = { AppStrings.text($0, $1, language: language.appLanguage) }
        let title = "# " + copy("昆虫世界 · 观察笔记", "Insect World · Observation notes")
        guard !entries.isEmpty else { return "\(title)\n\n(\(copy("还没有记录", "No notes yet")))\n" }
        var lines = [title, ""]
        for entry in entries {
            lines.append("## \(nameForSpeciesID(entry.speciesID) ?? entry.speciesID)")
            lines.append("")
            lines.append(entry.text.trimmingCharacters(in: .whitespacesAndNewlines))
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private func schedulePersist() {
        persistTask?.cancel()
        persistTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            self?.persistNow()
        }
    }

    private func persistNow() {
        persistTask?.cancel()
        persistTask = nil
        guard let data = try? JSONEncoder().encode(notes) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
