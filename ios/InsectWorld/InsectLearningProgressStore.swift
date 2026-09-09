import Foundation
import Observation

struct InsectQuizAttempt: Codable, Hashable {
    let selectedIndex: Int
    let isCorrect: Bool
    let answeredAt: Date
}

struct InsectLearningSummary: Equatable {
    let answered: Int
    let correct: Int
    let totalQuestions: Int
}

/// 将测验进度独立保存在设备端，供讲解和后续个性化问答共同使用。
@MainActor
@Observable
final class InsectLearningProgressStore {
    private let defaults: UserDefaults
    private let storageKey = "insectLearningProgress.v1"
    private(set) var attempts: [String: InsectQuizAttempt] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([String: InsectQuizAttempt].self, from: data) else { return }
        attempts = saved
    }

    func record(speciesID: String, questionID: String, selectedIndex: Int, correctIndex: Int) {
        attempts[key(speciesID: speciesID, questionID: questionID)] = InsectQuizAttempt(
            selectedIndex: selectedIndex, isCorrect: selectedIndex == correctIndex, answeredAt: .now
        )
        persist()
    }

    func selectedAnswer(for speciesID: String, questionID: String) -> Int? {
        attempts[key(speciesID: speciesID, questionID: questionID)]?.selectedIndex
    }

    func correctCount(for speciesID: String) -> Int {
        attempts.filter { $0.key.hasPrefix("\(speciesID)|") && $0.value.isCorrect }.count
    }

    func summary(totalQuestions: Int) -> InsectLearningSummary {
        InsectLearningSummary(
            answered: attempts.count,
            correct: attempts.values.filter(\.isCorrect).count,
            totalQuestions: totalQuestions
        )
    }

    func nextReviewSpeciesID() -> String? {
        let incorrectBySpecies = attempts.reduce(into: [String: Int]()) { counts, entry in
            guard !entry.value.isCorrect,
                  let speciesID = entry.key.split(separator: "|", maxSplits: 1).first else { return }
            counts[String(speciesID), default: 0] += 1
        }
        return incorrectBySpecies.max { lhs, rhs in
            lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value
        }?.key
    }

    /// 最近一次答错的题目优先复习。题目 ID 由同一份随包图鉴生成，因而可安全用于回到讲解页的锚点。
    func nextReviewQuestionID(for speciesID: String) -> String? {
        let prefix = "\(speciesID)|"
        let mostRecent = attempts
            .compactMap { key, attempt -> (questionID: String, answeredAt: Date)? in
                guard !attempt.isCorrect, key.hasPrefix(prefix) else { return nil }
                return (String(key.dropFirst(prefix.count)), attempt.answeredAt)
            }
            .max { lhs, rhs in lhs.answeredAt < rhs.answeredAt }
        return mostRecent?.questionID
    }

    private func key(speciesID: String, questionID: String) -> String { "\(speciesID)|\(questionID)" }

    private func persist() {
        guard let data = try? JSONEncoder().encode(attempts) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
