import Foundation
import Observation

struct InsectFieldPhoto: Codable, Identifiable, Hashable {
    let id: UUID
    let speciesID: String
    let filename: String
    let caption: String?
    let createdAt: Date
}

enum InsectFieldPhotoError: LocalizedError {
    case tooLarge

    var errorDescription: String? {
        "The selected observation photo is too large."
    }
}

/// 系统照片选择器导入的观察照片，仅保存到应用本地沙盒。
@MainActor
@Observable
final class InsectFieldPhotoStore {
    private let defaults: UserDefaults
    private let storageKey = "insectFieldPhotos.v1"
    private let directory: URL
    private let maximumPhotoBytes = 12 * 1024 * 1024
    private(set) var photos: [InsectFieldPhoto] = []
    @ObservationIgnored private var persistTask: Task<Void, Never>?

    deinit { persistTask?.cancel() }

    init(defaults: UserDefaults = .standard, directory: URL? = nil) {
        self.defaults = defaults
        self.directory = directory ?? Self.defaultDirectory()
        try? FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
        guard let data = defaults.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([InsectFieldPhoto].self, from: data) else { return }
        photos = saved.filter { FileManager.default.fileExists(atPath: self.url(for: $0).path) }
    }

    func photos(for speciesID: String) -> [InsectFieldPhoto] {
        photos.filter { $0.speciesID == speciesID }.sorted { $0.createdAt > $1.createdAt }
    }

    func add(data: Data, speciesID: String) throws {
        guard data.count <= maximumPhotoBytes else { throw InsectFieldPhotoError.tooLarge }
        let photo = InsectFieldPhoto(
            id: UUID(),
            speciesID: speciesID,
            filename: "\(UUID().uuidString).image",
            caption: nil,
            createdAt: .now
        )
        try data.write(to: url(for: photo), options: .atomic)
        photos.insert(photo, at: 0)
        persistNow()
    }

    func data(for photo: InsectFieldPhoto) -> Data? {
        try? Data(contentsOf: url(for: photo), options: .mappedIfSafe)
    }

    func updateCaption(_ caption: String, for photo: InsectFieldPhoto, persistImmediately: Bool = true) {
        guard let index = photos.firstIndex(where: { $0.id == photo.id }) else { return }
        let trimmed = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        photos[index] = InsectFieldPhoto(
            id: photo.id,
            speciesID: photo.speciesID,
            filename: photo.filename,
            caption: trimmed.isEmpty ? nil : trimmed,
            createdAt: photo.createdAt
        )
        persistImmediately ? persistNow() : schedulePersist()
    }

    /// 说明输入框专用：原样保存（理由同 MetalFieldNotesStore.edit），全是空白才视为没有说明。
    func editCaption(_ caption: String, for photo: InsectFieldPhoto) {
        guard let index = photos.firstIndex(where: { $0.id == photo.id }) else { return }
        photos[index] = InsectFieldPhoto(
            id: photo.id,
            speciesID: photo.speciesID,
            filename: photo.filename,
            caption: caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : caption,
            createdAt: photo.createdAt
        )
        schedulePersist()
    }

    func remove(_ photo: InsectFieldPhoto) {
        try? FileManager.default.removeItem(at: url(for: photo))
        photos.removeAll { $0.id == photo.id }
        persistNow()
    }

    func flush() { persistNow() }

    private func url(for photo: InsectFieldPhoto) -> URL { directory.appendingPathComponent(photo.filename) }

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
        guard let data = try? JSONEncoder().encode(photos) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("InsectWorldFieldPhotos", isDirectory: true)
    }
}
