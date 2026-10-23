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
/// 草稿与本次新加的照片记录在 `model.sightingEdit`（见 EditingState.swift），视图只是它的一层皮：
/// iPhone Duo 折叠/展开会重建视图树，草稿若在这里的 @State 就会丢。
struct SightingEditor: View {
    @Bindable var model: AppModel
    let speciesName: String
    let language: AppLanguage

    @State private var photoItem: PhotosPickerItem?
    @State private var inspectedPhoto: InsectFieldPhoto?
    @State private var photoError: String?
    @State private var isConfirmingDelete = false

    /// 会话结束（保存/取消/删除）的那一帧 sheet 还在收起动画里，此时读到 nil，给个空壳免得崩溃
    private var session: SightingEditSession {
        model.sightingEdit ?? SightingEditSession(original: Self.placeholder, draft: Self.placeholder, isNew: true)
    }
    private static let placeholder = InsectSighting(speciesID: "")
    private var draft: Binding<InsectSighting> {
        Binding(
            get: { session.draft },
            set: { model.sightingEdit?.draft = $0 }
        )
    }
    private var isNew: Bool { session.isNew }

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }
    private var photos: [InsectFieldPhoto] { model.fieldPhotos.photos(forSighting: session.draft.id) }
    private var hasChanges: Bool { session.hasChanges }
    private var canSave: Bool { !session.draft.isEmpty || !photos.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(copy("观察时间", "Observed"), selection: draft.observedAt, in: ...Date.now)
                        .accessibilityIdentifier("sighting-date")
                    TextField(copy("地点（例如：小区花坛、公园池塘边）", "Place (e.g. garden bed, pond edge)"), text: draft.place)
                        .accessibilityIdentifier("sighting-place")
                    Picker(copy("天气", "Weather"), selection: draft.weather) {
                        Text(copy("未记录", "Not recorded")).tag(SightingWeather?.none)
                        ForEach(SightingWeather.allCases) { weather in
                            Label(weather.title(language: language), systemImage: weather.systemImage)
                                .tag(SightingWeather?.some(weather))
                        }
                    }
                    .accessibilityIdentifier("sighting-weather")
                }

                Section(copy("看到了什么", "What you saw")) {
                    TextEditor(text: draft.note)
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
                                    model.deleteSightingInEdit()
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
                    Button(copy("取消", "Cancel")) { model.cancelSightingEdit() }
                        .accessibilityIdentifier("sighting-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy("保存", "Save")) { model.saveSightingEdit() }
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

    private func importPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        do {
            guard let original = try await item.loadTransferable(type: Data.self),
                  let data = await Task.detached(priority: .userInitiated, operation: {
                      InsectPhotoPipeline.prepare(original)
                  }).value else { throw PhotoImportError.invalidImage }
            let photo = try model.fieldPhotos.add(data: data, speciesID: session.draft.speciesID, sightingID: session.draft.id)
            model.sightingEdit?.addedPhotoIDs.append(photo.id)
        } catch {
            photoError = copy("无法导入这张照片，请换一张图片重试。", "This photo could not be imported. Try another image.")
        }
    }
}
