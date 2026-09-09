import Foundation
import Observation

struct InsectQuestionRecord: Codable, Identifiable, Hashable {
    let id: UUID
    let question: String
    let speciesID: String
    let speciesName: String
    let answer: String
    let sources: [String]
    let createdAt: Date

    init(
        question: String,
        speciesID: String,
        speciesName: String,
        answer: String,
        sources: [String],
        createdAt: Date = .now
    ) {
        self.id = UUID()
        self.question = question
        self.speciesID = speciesID
        self.speciesName = speciesName
        self.answer = answer
        self.sources = sources
        self.createdAt = createdAt
    }
}

/// 本地问答历史。仅保留最近记录，后续接入云端回答服务时仍可沿用同一会话层。
@MainActor
@Observable
final class InsectQuestionHistoryStore {
    private let defaults: UserDefaults
    private let storageKey = "insectQuestionHistory.v1"
    private let maximumRecords = 12
    private(set) var records: [InsectQuestionRecord] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: storageKey),
              let restored = try? JSONDecoder().decode([InsectQuestionRecord].self, from: data) else { return }
        records = restored.sorted { $0.createdAt > $1.createdAt }
    }

    func append(_ answer: InsectQuestionAnswerer.Answer) {
        append(
            question: answer.question,
            speciesID: answer.species.id,
            speciesName: answer.species.name,
            answer: answer.text,
            sources: answer.sources
        )
    }

    func append(question: String, speciesID: String, speciesName: String, answer: String, sources: [String]) {
        records.removeAll { $0.question == question && $0.speciesID == speciesID }
        records.insert(
            InsectQuestionRecord(
                question: question, speciesID: speciesID, speciesName: speciesName, answer: answer, sources: sources
            ),
            at: 0
        )
        records = Array(records.prefix(maximumRecords))
        persist()
    }

    func clear() {
        records = []
        defaults.removeObject(forKey: storageKey)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
