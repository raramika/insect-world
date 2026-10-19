import Foundation

/// 将用户主动选择的离线记录整理成可移植 Markdown；不会包含任何服务密钥或应用配置。
@MainActor
struct InsectLearningProfileExporter {
    let catalog: MetalInsectCatalog
    let favorites: InsectFavoritesStore
    let notes: MetalFieldNotesStore
    let progress: InsectLearningProgressStore
    let questionHistory: InsectQuestionHistoryStore
    let fieldPhotos: InsectFieldPhotoStore
    var sightings: InsectSightingStore? = nil

    func markdown() -> String {
        let copy: (String, String) -> String = { AppStrings.text($0, $1, language: catalog.language.appLanguage) }
        let separator = catalog.language.usesChineseCatalog ? "：" : ": "
        let totalQuestions = catalog.guides.values.reduce(0) { $0 + $1.quiz.count }
        let summary = progress.summary(totalQuestions: totalQuestions)
        let names = Dictionary(uniqueKeysWithValues: catalog.insects.map { ($0.id, $0) })
        var lines = [
            "# " + copy("昆虫世界 · 我的学习档案", "Insect World · My learning profile"),
            "",
            copy("导出时间", "Exported") + separator + ISO8601DateFormatter().string(from: .now),
            "",
            "## " + copy("学习进度", "Learning progress"),
            "",
            "- " + copy("已答", "Answered") + separator + "\(summary.answered) / \(summary.totalQuestions)",
            "- " + copy("已掌握", "Mastered") + separator + masteredCount(summary.correct, language: catalog.language),
            ""
        ]

        lines += ["## " + copy("收藏标本", "Favorite specimens"), ""]
        let favoriteSpecies = favorites.speciesIDs.sorted().compactMap { names[$0] }
        if favoriteSpecies.isEmpty {
            lines.append("(" + copy("暂无收藏", "No favorites yet") + ")")
        } else {
            lines += favoriteSpecies.map { species in
                let latinName = catalog.language.usesChineseCatalog
                    ? "（\(species.latin)）"
                    : " (\(species.latin))"
                return "- \(species.name)\(latinName)"
            }
        }
        lines.append("")

        lines += ["## " + copy("最近问答", "Recent questions"), ""]
        if questionHistory.records.isEmpty {
            lines.append("(" + copy("暂无问答", "No questions yet") + ")")
        } else {
            for record in questionHistory.records {
                lines += [
                    "### \(record.question)",
                    "",
                    copy("标本", "Specimen") + separator + record.speciesName,
                    "",
                    record.answer,
                    "",
                    copy("来源", "Sources") + separator + record.sources.joined(separator: ", "),
                    ""
                ]
            }
        }

        lines += ["## " + copy("观察照片索引", "Observation photo index"), ""]
        if fieldPhotos.photos.isEmpty {
            lines.append("(" + copy("暂无观察照片", "No observation photos yet") + ")")
        } else {
            let formatter = ISO8601DateFormatter()
            for photo in fieldPhotos.photos.sorted(by: { $0.createdAt > $1.createdAt }) {
                let speciesName = names[photo.speciesID]?.name ?? photo.speciesID
                lines.append("- " + speciesName + " · " + formatter.string(from: photo.createdAt))
                if let caption = photo.caption?.trimmingCharacters(in: .whitespacesAndNewlines), !caption.isEmpty {
                    lines.append("  - " + copy("说明", "Caption") + separator + caption)
                }
            }
            lines.append("")
            lines.append("> " + copy("照片文件仅保存在本机；本档案包含其标本归属、时间与说明。", "Photo files stay only on this device; this profile includes their specimen, date, and caption."))
        }
        lines.append("")

        lines += ["## " + copy("田野笔记", "Field notes"), "", notes.exportMarkdown(nameForSpeciesID: { names[$0]?.name }, language: catalog.language)]
        if let section = sightings?.markdown(
            nameForSpeciesID: { names[$0]?.name },
            photoCount: { fieldPhotos.photos(forSighting: $0).count },
            language: catalog.language.appLanguage
        ) {
            lines += ["## " + copy("观察记录", "Sightings"), "", section]
        }
        return lines.joined(separator: "\n")
    }

    private func masteredCount(_ count: Int, language: MetalInsectCatalog.Language) -> String {
        if language.usesChineseCatalog { return "\(count) 题" }
        if language == .en { return "\(count) \(count == 1 ? "question" : "questions")" }
        return "\(count)"
    }
}
