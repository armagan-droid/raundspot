import AVKit
import PhotosUI
import SwiftData
import SwiftUI

/// The progress tab's row to G4 (specs/15).
struct DiarySection: SwiftUI.View {
    let diary: PhotoDiary

    var body: some SwiftUI.View {
        Section {
            NavigationLink { DiaryPage(diary: diary) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "photo.stack").font(.title).foregroundStyle(Theme.accentText).frame(width: 36).accessibilityHidden(true)
                    if diary.photos.isEmpty {
                        Text("story.intro").font(.headline)
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("story.day \(diary.day(Date()))").font(.headline)
                            Text("story.photos \(diary.photos.count)").font(.callout).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .frame(minHeight: 44)
            }
        } header: { PlainHeader("story.title") }
    }
}

/// The system picker (no library access) and the copying of what was picked.
struct AddPhotosButton: SwiftUI.View {
    let diary: PhotoDiary
    var wide = true
    @State private var picked: [PhotosPickerItem] = []
    @State private var busy = false
    @State private var failed = 0
    @State private var added = 0

    var body: some SwiftUI.View {
        VStack(spacing: 6) {
            PhotosPicker(selection: $picked, maxSelectionCount: 30, matching: .images) {
                if busy { ProgressView() } else { Label("story.add", systemImage: "plus") }
            }
            .buttonStyle(QuietButtonStyle(wide: wide))
            .disabled(busy)
            if failed > 0 { Text("story.add.failed \(failed)").font(.footnote).foregroundStyle(Theme.warningText) }
            else if added > 0 { Text("story.add.done \(added)").font(.footnote).foregroundStyle(Theme.muted) }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            busy = true
            failed = 0
            added = 0
            Task {
                for item in items {
                    do {
                        guard let data = try await item.loadTransferable(type: Data.self) else { throw PhotoDiary.Failure.unreadable }
                        try await diary.add(data)
                        added += 1
                    } catch { failed += 1 }
                }
                busy = false
            }
        }
    }
}

/// G4: the photos, the choices and the video (specs/15).
struct DiaryPage: SwiftUI.View {
    let diary: PhotoDiary
    @Query(sort: \StoredSession.startedAt) private var sessions: [StoredSession]
    @State private var showsKcal = true
    @State private var hidesFaces = false
    @State private var edited: DiaryPhoto?
    @State private var asksDelete = false
    @State private var task: Task<Void, Never>?
    @State private var progress = 0.0
    @State private var failed = false
    @State private var output: Made?

    struct Made: Identifiable { let id = UUID(); let video: StoryVideo.Output }

    private var stats: StoryStats? {
        guard let a = diary.photos.first, let b = diary.photos.last else { return nil }
        return StoryStats.make(sessions, first: a.takenAt, last: b.takenAt, eskivIds: Set(ExerciseCatalog.eskivIds))
    }

    var body: some SwiftUI.View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if diary.photos.isEmpty {
                    Text("story.how").font(.body)
                } else {
                    let day = diary.day(Date())
                    VStack(alignment: .leading, spacing: 8) {
                        Text("story.day \(day)").font(.display(76)).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                        ProgressView(value: Double(min(day, PhotoDiary.goalDays)), total: Double(PhotoDiary.goalDays)).tint(Theme.accent).accessibilityHidden(true)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 14) {
                        ForEach(diary.photos) { p in
                            Button { edited = p } label: { DiaryTile(photo: p, day: diary.day(p.takenAt)) }.buttonStyle(.plain)
                        }
                    }
                }
                AddPhotosButton(diary: diary)
                if !diary.photos.isEmpty { video }
                Text("story.privacy").font(.footnote).foregroundStyle(Theme.muted)
            }
            .padding(Theme.margin)
        }
        .background(Theme.pageBackground)
        .navigationTitle(Text("story.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !diary.photos.isEmpty {
                Button("story.delete_all", systemImage: "trash", role: .destructive) { asksDelete = true }
                    .confirmationDialog("story.delete_all.confirm", isPresented: $asksDelete, titleVisibility: .visible) {
                        Button("story.delete_all", role: .destructive) { try? diary.deleteAll() }
                    }
            }
        }
        .sheet(item: $edited) { DiaryPhotoSheet(diary: diary, photo: $0) }
        .sheet(item: $output, onDismiss: StoryVideo.clean) { StoryPreview(output: $0.video) }
        .onDisappear { task?.cancel() }
    }

    @ViewBuilder private var video: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 14) {
            if let stats {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(stats.lines(kcal: showsKcal), id: \.self) { Text(verbatim: $0).font(.callout.weight(.semibold)) }
                }
                if stats.averageKcal != nil { Toggle("story.kcal", isOn: $showsKcal) }
            }
            Toggle("story.hide_faces", isOn: $hidesFaces)
            if task != nil {
                ProgressView(value: progress) { Text("story.making").font(.callout) }
                Button("story.cancel") { task?.cancel() }.buttonStyle(QuietButtonStyle(wide: true))
            } else {
                Button("story.make", action: make).buttonStyle(AccentButtonStyle(wide: true)).disabled(diary.photos.count < 2)
                if diary.photos.count < 2 { Text("story.needs_two").font(.footnote).foregroundStyle(Theme.muted) }
            }
            if failed { Text("story.failed").font(.footnote).foregroundStyle(Theme.warningText) }
        }
        .tint(Theme.accentText)
        .card()
    }

    static func content(_ diary: PhotoDiary, lines: [String], hidesFaces: Bool) -> StoryVideo.Content {
        let photos = StoryVideo.sample(diary.photos.count).map { diary.photos[$0] }
        let last = photos.last.map { diary.day($0.takenAt) } ?? 1
        let slides = photos.map { p in
            let day = diary.day(p.takenAt)
            return StoryVideo.Slide(url: p.url, label: String(localized: "story.video.day \(day)"), progress: Double(day) / Double(max(last, 1)))
        }
        return StoryVideo.Content(slides: slides, lines: lines, brand: AppBrand.name, hidesFaces: hidesFaces)
    }

    private func make() {
        guard let stats else { return }
        let content = Self.content(diary, lines: stats.lines(kcal: showsKcal), hidesFaces: hidesFaces)
        failed = false
        progress = 0
        StoryVideo.clean()
        task = Task {
            do {
                let video = try await StoryVideo.make(content) { p in Task { @MainActor in progress = p } }
                if Task.isCancelled { StoryVideo.clean() } else { output = Made(video: video) }
            } catch is CancellationError {
            } catch { failed = true }
            task = nil
        }
    }
}

private struct DiaryTile: SwiftUI.View {
    let photo: DiaryPhoto
    let day: Int
    @State private var image: CGImage?

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 4) {
            Theme.quietSurface.aspectRatio(3 / 4, contentMode: .fit)
                .overlay { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }
                .clipShape(.rect(cornerRadius: 14))
            Text("story.day \(day)").font(.subheadline.bold())
            Text(photo.takenAt.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(Theme.muted)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .task(id: photo.url) { image = await Self.load(photo.url) }
    }

    @concurrent static func load(_ url: URL) async -> CGImage? { PhotoDiary.picture(url, maxPixels: 480) }
}

/// A photo's date, and its deletion.
private struct DiaryPhotoSheet: SwiftUI.View {
    let diary: PhotoDiary
    let photo: DiaryPhoto
    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(diary: PhotoDiary, photo: DiaryPhoto) {
        self.diary = diary
        self.photo = photo
        _date = State(initialValue: photo.takenAt)
    }

    var body: some SwiftUI.View {
        NavigationStack {
            Form {
                Group {
                    DatePicker("story.date", selection: $date, in: ...Date(), displayedComponents: .date)
                    Button("story.delete", role: .destructive) {
                        diary.delete(photo)
                        dismiss()
                    }
                }
                .listRowBackground(Theme.cardSurface)
            }
            .themedPage()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("story.done") {
                        if date != photo.takenAt { diary.setDate(photo, date) }
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// The finished video: watched first, then shared by the user.
struct StoryPreview: SwiftUI.View {
    let output: StoryVideo.Output
    @State private var player: AVPlayer
    @Environment(\.dismiss) private var dismiss

    init(output: StoryVideo.Output) {
        self.output = output
        _player = State(initialValue: AVPlayer(url: output.url))
    }

    var body: some SwiftUI.View {
        VStack(spacing: 14) {
            VideoPlayer(player: player).aspectRatio(9 / 16, contentMode: .fit).clipShape(.rect(cornerRadius: Theme.cornerRadius))
            if output.facesNotFound > 0 {
                Text("story.faces_not_found \(output.facesNotFound)").font(.callout.bold()).foregroundStyle(Theme.warningText).multilineTextAlignment(.center)
            }
            ShareLink(item: output.url) { Label("story.share", systemImage: "square.and.arrow.up") }.buttonStyle(AccentButtonStyle(wide: true))
            Button("training.close") { dismiss() }.buttonStyle(QuietButtonStyle(wide: true))
        }
        .padding(Theme.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.pageBackground)
        .onAppear { player.play() }
        .onDisappear { player.pause() }
    }
}
