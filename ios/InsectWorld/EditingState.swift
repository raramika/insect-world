import Foundation

/// 正在新建或编辑的一次观察。
///
/// 放在 AppModel 而不是编辑器的 @State 里：iPhone Duo 折叠/展开会让根视图在侧栏与标签栏
/// 两种布局之间切换，整棵子树重建，写到一半的地点、天气、文字若在视图里就跟着没了。
/// 改动在点「保存」之前只停留在 draft 里；照片导入时就写进照片库（得先落盘才能显示缩略图），
/// 所以取消时要把这次编辑里新加的照片删掉，不留孤儿文件。
struct SightingEditSession: Identifiable, Equatable {
    let original: InsectSighting
    var draft: InsectSighting
    var addedPhotoIDs: [UUID] = []
    let isNew: Bool

    var id: UUID { original.id }
    var hasChanges: Bool { draft != original || !addedPhotoIDs.isEmpty }
}

/// 图鉴的搜索词与筛选。同样放在 AppModel：折叠/展开后用户还停在刚才筛出的那几只虫上。
struct CatalogFilter: Equatable {
    var query = ""
    var notedOnly = false
    var favoritesOnly = false
    var order: String?

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isFiltering: Bool { !trimmedQuery.isEmpty || notedOnly || favoritesOnly || order != nil }
}

extension AppModel {
    // MARK: 观察编辑

    func beginSightingEdit(_ sighting: InsectSighting) {
        sightingEdit = SightingEditSession(
            original: sighting,
            draft: sighting,
            isNew: sightings.sighting(id: sighting.id) == nil
        )
    }

    func beginNewSighting(speciesID: String) {
        beginSightingEdit(InsectSighting(speciesID: speciesID))
    }

    /// 保存草稿并结束编辑。没有内容（也没有照片）的新观察不保存。
    func saveSightingEdit() {
        guard let session = sightingEdit else { return }
        let hasPhotos = !fieldPhotos.photos(forSighting: session.draft.id).isEmpty
        guard !session.draft.isEmpty || hasPhotos else { return }
        sightings.save(session.draft, hasPhotos: hasPhotos)
        sightingEdit = nil
        recordSavedSighting(isNew: session.isNew)
    }

    /// 放弃草稿：新建时导入的照片随草稿一起作废；编辑已有记录时只撤掉这次新加的。
    func cancelSightingEdit() {
        guard let session = sightingEdit else { return }
        for id in session.addedPhotoIDs {
            if let photo = fieldPhotos.photos.first(where: { $0.id == id }) { fieldPhotos.remove(photo) }
        }
        sightingEdit = nil
    }

    func deleteSightingInEdit() {
        guard let session = sightingEdit else { return }
        fieldPhotos.removeAll(forSighting: session.draft.id)
        sightings.remove(id: session.draft.id)
        sightingEdit = nil
    }

    // MARK: 野外检索表

    /// 打开检索表；已经开着（例如刚折叠/展开过）就接着上次的进度。
    func openFieldKey() {
        if fieldKey == nil {
            fieldKey = FieldKey(speciesIDs: MetalInsectCatalog.load().insects.map(\.id))
        }
    }

    func closeFieldKey() {
        fieldKey = nil
    }
}
