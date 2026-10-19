import Foundation
import ImageIO
import Observation
import UIKit

struct InsectFieldPhoto: Codable, Identifiable, Hashable {
    let id: UUID
    let speciesID: String
    let filename: String
    let caption: String?
    let createdAt: Date
    /// 属于哪一次观察（InsectSighting.id）。旧版本存下的照片没有这个字段，解码为 nil，
    /// 仍按物种归档，照常显示。
    var sightingID: UUID? = nil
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
        let hadSavedData = defaults.data(forKey: storageKey) != nil
        let saved = ResilientStorage.loadArray(InsectFieldPhoto.self, key: storageKey, defaults: defaults)
        photos = saved.filter { FileManager.default.fileExists(atPath: self.url(for: $0).path) }
        // 记录读不出来时不清理：那些文件可能正是这批读坏的记录指向的照片
        let recordsIntact = !hadSavedData || defaults.data(forKey: ResilientStorage.backupKey(for: storageKey)) == nil
        if recordsIntact { removeOrphanedFiles() }
    }

    /// 删掉没有任何记录指向的照片文件。原先只在「记录在、文件不在」时清理记录，
    /// 反过来的情况（导入中途失败、记录被丢）文件会永远占着空间。
    private func removeOrphanedFiles() {
        let referenced = Set(photos.map(\.filename))
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        for name in files where !referenced.contains(name) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    func photos(for speciesID: String) -> [InsectFieldPhoto] {
        photos.filter { $0.speciesID == speciesID }.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    func add(data: Data, speciesID: String, sightingID: UUID? = nil) throws -> InsectFieldPhoto {
        guard data.count <= maximumPhotoBytes else { throw InsectFieldPhotoError.tooLarge }
        let photo = InsectFieldPhoto(
            id: UUID(),
            speciesID: speciesID,
            filename: "\(UUID().uuidString).image",
            caption: nil,
            createdAt: .now,
            sightingID: sightingID
        )
        try data.write(to: url(for: photo), options: .atomic)
        photos.insert(photo, at: 0)
        persistNow()
        return photo
    }

    /// 某一次观察下的照片，按拍摄导入时间排列
    func photos(forSighting sightingID: UUID) -> [InsectFieldPhoto] {
        photos.filter { $0.sightingID == sightingID }.sorted { $0.createdAt < $1.createdAt }
    }

    /// 删除一次观察时连同它的照片一起删（文件和记录）
    func removeAll(forSighting sightingID: UUID) {
        let doomed = photos.filter { $0.sightingID == sightingID }
        guard !doomed.isEmpty else { return }
        for photo in doomed { try? FileManager.default.removeItem(at: url(for: photo)) }
        photos.removeAll { $0.sightingID == sightingID }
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
            createdAt: photo.createdAt,
            sightingID: photo.sightingID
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
            createdAt: photo.createdAt,
            sightingID: photo.sightingID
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

    /// 按需缩小解码，并放到后台线程做。
    ///
    /// 原先缩略图直接 `UIImage(data:)` 解整张 2048px 原图：每张约 12MB 内存，还在主线程解码，
    /// 照片一多滚动就卡、内存猛涨。ImageIO 的缩略图接口只解到目标尺寸。
    func image(for photo: InsectFieldPhoto, maxPixelSize: Int) async -> UIImage? {
        let url = url(for: photo)
        return await Task.detached(priority: .userInitiated) {
            Self.downsampledImage(at: url, maxPixelSize: maxPixelSize)
        }.value
    }

    nonisolated static func downsampledImage(at url: URL, maxPixelSize: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: image)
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
        guard let data = try? JSONEncoder().encode(photos) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("InsectWorldFieldPhotos", isDirectory: true)
    }
}
