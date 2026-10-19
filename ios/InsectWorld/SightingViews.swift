import PhotosUI
import SwiftUI

/// 笔记页里「观察记录」列表的一行：日期、天气、地点、笔记摘要、照片数。
struct SightingRow: View {
    let sighting: InsectSighting
    let photoCount: Int
    let language: AppLanguage

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(sighting.observedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(AppTheme.display(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)
                if let weather = sighting.weather {
                    Image(systemName: weather.systemImage)
                        .foregroundStyle(AppTheme.bronze)
                        .accessibilityLabel(weather.title(language: language))
                }
                Spacer(minLength: 0)
                if photoCount > 0 {
                    Label("\(photoCount)", systemImage: "photo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(copy("照片 \(photoCount) 张", "\(photoCount) photo\(photoCount == 1 ? "" : "s")"))
                }
            }
            let place = sighting.place.trimmingCharacters(in: .whitespacesAndNewlines)
            if !place.isEmpty {
                Label(place, systemImage: "mappin.and.ellipse")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            let note = sighting.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !note.isEmpty {
                Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// 新增或编辑一次观察。
///
/// 改动在点「保存」之前只停留在草稿里；只有照片是导入时就写进照片库的（文件得先落盘
/// 才能显示缩略图），所以取消时要把这次编辑里新加的照片删掉，不留孤儿文件。
struct SightingEditor: View {
    @Bindable var model: AppModel
    let speciesName: String
    let isNew: Bool
    let language: AppLanguage

    @Environment(\.dismiss) private var dismiss
    @State private var draft: InsectSighting
    @State private var photoItem: PhotosPickerItem?
    @State private var addedPhotoIDs: [UUID] = []
    @State private var inspectedPhoto: InsectFieldPhoto?
    @State private var photoError: String?
    @State private var isConfirmingDelete = false
    private let original: InsectSighting

    init(model: AppModel, sighting: InsectSighting, speciesName: String, isNew: Bool, language: AppLanguage) {
        self.model = model
        self.speciesName = speciesName
        self.isNew = isNew
        self.language = language
        original = sighting
        _draft = State(initialValue: sighting)
    }

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }
    private var photos: [InsectFieldPhoto] { model.fieldPhotos.photos(forSighting: draft.id) }
    private var hasChanges: Bool { draft != original || !addedPhotoIDs.isEmpty }
    private var canSave: Bool { !draft.isEmpty || !photos.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(copy("观察时间", "Observed"), selection: $draft.observedAt, in: ...Date.now)
                        .accessibilityIdentifier("sighting-date")
                    TextField(copy("地点（例如：小区花坛、公园池塘边）", "Place (e.g. garden bed, pond edge)"), text: $draft.place)
                        .accessibilityIdentifier("sighting-place")
                    Picker(copy("天气", "Weather"), selection: $draft.weather) {
                        Text(copy("未记录", "Not recorded")).tag(SightingWeather?.none)
                        ForEach(SightingWeather.allCases) { weather in
                            Label(weather.title(language: language), systemImage: weather.systemImage)
                                .tag(SightingWeather?.some(weather))
                        }
                    }
                    .accessibilityIdentifier("sighting-weather")
                }

                Section(copy("看到了什么", "What you saw")) {
                    TextEditor(text: $draft.note)
                        .frame(minHeight: 140)
                        .accessibilityLabel(copy("观察笔记", "Observation notes"))
                        .accessibilityIdentifier("sighting-note")
                }

                Section(copy("照片（\(photos.count)）", "Photos (\(photos.count))")) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(copy("添加这次观察的照片", "Add a photo from this sighting"), systemImage: "photo.badge.plus")
                    }
                    .accessibilityIdentifier("sighting-add-photo")
                    if !photos.isEmpty {
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 12) {
                                ForEach(photos) { photo in
                                    FieldPhotoThumbnail(photo: photo, store: model.fieldPhotos, language: language) {
                                        inspectedPhoto = photo
                                    }
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                if !isNew {
                    Section {
                        Button(copy("删除这次观察", "Delete this sighting"), role: .destructive) { isConfirmingDelete = true }
                            .accessibilityIdentifier("sighting-delete")
                            .confirmationDialog(copy("删除这次观察？", "Delete this sighting?"), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                                Button(copy("删除", "Delete"), role: .destructive) {
                                    model.fieldPhotos.removeAll(forSighting: draft.id)
                                    model.sightings.remove(id: draft.id)
                                    dismiss()
                                }
                            } message: {
                                Text(copy("这次观察的记录和照片都会删除，无法撤销。", "Its notes and photos will be deleted. This can’t be undone."))
                            }
                    }
                }
            }
            .navigationTitle(isNew ? copy("新的观察", "New sighting") : speciesName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(copy("取消", "Cancel")) { cancel() }
                        .accessibilityIdentifier("sighting-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy("保存", "Save")) {
                        model.sightings.save(draft, hasPhotos: !photos.isEmpty)
                        dismiss()
                    }
                    .disabled(!canSave)
                    .accessibilityIdentifier("sighting-save")
                }
            }
            // 有未保存的改动时不许下滑关掉：那等于悄悄丢弃
            .interactiveDismissDisabled(hasChanges)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await importPhoto(item) }
            }
            .sheet(item: $inspectedPhoto) { photo in
                FieldPhotoViewer(photo: photo, store: model.fieldPhotos, language: language)
            }
            .alert(copy("照片导入失败", "Photo import failed"), isPresented: Binding(
                get: { photoError != nil }, set: { if !$0 { photoError = nil } }
            )) { Button(copy("好", "OK"), role: .cancel) { photoError = nil } } message: { Text(photoError ?? "") }
        }
    }

    private func cancel() {
        // 新建时导入的照片随草稿一起作废；编辑已有记录时只撤掉这次新加的
        for id in addedPhotoIDs {
            if let photo = model.fieldPhotos.photos.first(where: { $0.id == id }) { model.fieldPhotos.remove(photo) }
        }
        dismiss()
    }

    private func importPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        do {
            guard let original = try await item.loadTransferable(type: Data.self),
                  let data = await Task.detached(priority: .userInitiated, operation: {
                      InsectPhotoPipeline.prepare(original)
                  }).value else { throw PhotoImportError.invalidImage }
            let photo = try model.fieldPhotos.add(data: data, speciesID: draft.speciesID, sightingID: draft.id)
            addedPhotoIDs.append(photo.id)
        } catch {
            photoError = copy("无法导入这张照片，请换一张图片重试。", "This photo could not be imported. Try another image.")
        }
    }
}
