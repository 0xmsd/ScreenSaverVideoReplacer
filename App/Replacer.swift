import SwiftUI
import UniformTypeIdentifiers

@main
struct Replacer: App {
  var body: some Scene {
    Window("ScreenSaver Video Replacer", id: "main") {
      Workspace().frame(minWidth: 850, minHeight: 610)
    }.defaultSize(width: 960, height: 680)
  }
}

struct Plan: Identifiable {
  let id = UUID()
  let job: Transaction
  let restoring: Bool
}

struct Workspace: View {
  @State private var scenes = [SceneFile]()
  @State private var backups = [Backup]()
  @State private var selected: SceneFile?
  @State private var movie: Movie?
  @State private var history = false
  @State private var hovering = false
  @State private var query = ""
  @State private var busy = ""
  @State private var message = ""
  @State private var plan: Plan?
  @State private var pendingTrash: Backup?
  @State private var completed: SceneFile?
  private var filtered: [SceneFile] {
    scenes.filter {
      query.isEmpty
        || [$0.name, $0.category, $0.german, $0.key].joined(separator: " ")
          .localizedCaseInsensitiveContains(query)
    }
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Picker("Mode", selection: $history) {
          Text("Replace").tag(false)
          Text("Backups (\(backups.count))").tag(true)
        }.labelsHidden().pickerStyle(.segmented).frame(width: 240)
        Spacer()
        Button("Screen Saver Settings", systemImage: "gearshape") { settings() }
        Button("Scan again", systemImage: "arrow.clockwise") { scan() }
          .labelStyle(.iconOnly).help("Scan installed videos and backups again")
      }.padding()
      Divider()
      if history {
        library
      } else {
        HStack(spacing: 0) {
          sourcePanel
          Divider()
          gallery
        }
      }
      Divider()
      footer
    }
    .disabled(!busy.isEmpty)
    .onAppear { scan() }
    .sheet(item: $plan) { action in
      Confirmation(plan: action) {
        plan = nil
        commit(action)
      }
    }
    .alert(
      "ScreenSaver Video Replacer",
      isPresented: Binding(get: { !message.isEmpty }, set: { if !$0 { message = "" } })
    ) {
      Button("OK") {}
    } message: {
      Text(message)
    }
  }

  private var sourcePanel: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("1. Choose a video").font(.title3.bold())
      VStack(spacing: 12) {
        if let movie {
          Image(decorative: movie.image, scale: 1).resizable().scaledToFit().clipShape(
            .rect(cornerRadius: 8))
          Text(movie.url.lastPathComponent).font(.headline).lineLimit(2).truncationMode(.middle)
          Text(movie.details).font(.caption).foregroundStyle(.secondary)
        } else {
          Image(systemName: "film.stack").font(.system(size: 38)).foregroundStyle(.tint)
          Text("Drop a video here").font(.headline)
          Text("QuickTime MOV · H.264 or HEVC").font(.callout).foregroundStyle(.secondary)
        }
        Button(movie == nil ? "Browse…" : "Change Video…") {
          let panel = NSOpenPanel()
          panel.allowedContentTypes = [.movie]
          if panel.runModal() == .OK, let url = panel.url { load(url) }
        }.controlSize(.large)
      }.multilineTextAlignment(.center).padding(14).frame(maxWidth: .infinity, minHeight: 216)
        .background(Color.accentColor.opacity(hovering ? 0.16 : 0.045), in: .rect(cornerRadius: 14))
        .overlay(
          RoundedRectangle(cornerRadius: 14).stroke(
            Color.accentColor.opacity(0.55), style: StrokeStyle(lineWidth: 1.4, dash: [6, 4]))
        )
        .dropDestination(for: URL.self) { urls, _ in
          guard busy.isEmpty, urls.count == 1, let url = urls.first, url.isFileURL else {
            return false
          }
          load(url)
          return true
        } isTargeted: {
          hovering = $0
        }
      if let issue = movie?.issue {
        Text(issue).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      Label("Automatic backup", systemImage: "clock.arrow.circlepath").font(.headline)
      Text("Every change saves the current video first. Restore any saved version in Backups.")
        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.padding(20).frame(width: 320)
  }

  private var gallery: some View {
    VStack(spacing: 14) {
      HStack {
        Text("2. Choose a screen saver").font(.title3.bold())
        Spacer()
        TextField("Search \(scenes.count) scenes", text: $query).textFieldStyle(.roundedBorder)
          .frame(width: 165)
      }
      if filtered.isEmpty {
        ContentUnavailableView(
          scenes.isEmpty ? "No installed scenes" : "No matches", systemImage: "display",
          description: Text(
            scenes.isEmpty
              ? "Download an Aerial in Screen Saver Settings, then scan again."
              : "Try another name or category."))
      } else {
        ScrollView {
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 195), spacing: 16)], spacing: 18) {
            ForEach(filtered) { item in
              Button {
                selected = item
                completed = nil
              } label: {
                VStack(alignment: .leading, spacing: 5) {
                  Thumbnail(url: item.url).id(item.stamp)
                    .overlay(alignment: .topTrailing) {
                      if selected?.id == item.id {
                        Image(systemName: "checkmark.circle.fill").font(.title2)
                          .symbolRenderingMode(.palette)
                          .foregroundStyle(.white, Color.accentColor).padding(8)
                      }
                    }
                  Text(item.name).font(.headline).lineLimit(1)
                  Text("\(item.category)  ·  \(item.shortID)").font(.caption).foregroundStyle(
                    .secondary)
                  if let reason = item.blocked {
                    Label(reason, systemImage: "lock.fill").font(.caption).foregroundStyle(
                      .secondary)
                  } else if custom(item) {
                    Label("Possibly customized", systemImage: "exclamationmark.triangle").font(
                      .caption
                    ).foregroundStyle(.orange)
                  }
                }.padding(7).background(
                  selected?.id == item.id ? Color.accentColor.opacity(0.14) : .clear,
                  in: .rect(cornerRadius: 12)
                )
                .overlay(
                  RoundedRectangle(cornerRadius: 12).stroke(
                    selected?.id == item.id ? Color.accentColor : .clear, lineWidth: 2))
              }.buttonStyle(.plain).disabled(item.blocked != nil).help(item.id)
            }
          }.padding(3)
        }.onChange(of: query) { _, _ in
          if !filtered.contains(where: { $0.id == selected?.id }) { selected = nil }
        }
      }
    }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity).background(.background)
  }

  private var library: some View {
    List(backups) { backup in
      let scene = scenes.first { $0.key == backup.key }
      HStack(spacing: 14) {
        Thumbnail(url: backup.url).frame(width: 116)
        VStack(alignment: .leading) {
          Text(scene?.name ?? "Scene unavailable").font(.headline)
          Text(backup.date.formatted(date: .abbreviated, time: .standard))
          Text(backup.key).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([backup.url]) }
        if let scene, scene.blocked == nil {
          Button("Restore…") {
            plan = Plan(
              job: Transaction(scene: scene, source: backup.url, hash: backup.hash), restoring: true
            )
          }
        } else {
          Text(scene?.blocked ?? "Missing target")
        }
        Button("Move to Trash…", systemImage: "trash", role: .destructive) {
          pendingTrash = backup
        }.labelStyle(.iconOnly).help("Move this backup to Trash")
      }.buttonStyle(.borderless).padding(.vertical, 6)
    }.alert(
      "Move this backup to Trash?",
      isPresented: Binding(
        get: { pendingTrash != nil }, set: { if !$0 { pendingTrash = nil } }
      ), presenting: pendingTrash
    ) { backup in
      Button("Cancel", role: .cancel) {}
      Button("Move to Trash", role: .destructive) {
        do {
          try Vault().trash(backup)
          backups.removeAll { $0.id == backup.id }
        } catch { message = error.localizedDescription }
      }
    } message: { backup in
      Text(trashDetails(backup))
    }.overlay {
      if backups.isEmpty {
        ContentUnavailableView(
          "No backups yet", systemImage: "clock.arrow.circlepath",
          description: Text("Saved videos will appear here after your first change."))
      }
    }
  }

  private func trashDetails(_ backup: Backup) -> String {
    let name = scenes.first { $0.key == backup.key }?.name ?? backup.key
    let others = backups.filter { $0.key == backup.key && $0.id != backup.id }
    let note: String
    if others.isEmpty {
      note = "This is the last backup for this scene."
    } else if others.contains(where: { $0.hash == backup.hash }) {
      note = "Another backup has the same recorded checksum."
    } else {
      note = "This is the only backup of this version."
    }
    return
      "\(name) · \(backup.date.formatted(date: .abbreviated, time: .standard))\n\n\(note) The installed video will stay unchanged."
  }

  private var footer: some View {
    HStack {
      if !busy.isEmpty {
        ProgressView().controlSize(.small)
        Text(busy)
      } else if let completed {
        Text("File verified. Select “\(completed.name)” in Screen Saver Settings.")
      } else if history {
        Text("Restoring a version also backs up the current video.")
      } else {
        Text(
          selected.map { "3. Review · \($0.name) (\($0.shortID))" } ?? "3. Review your selection"
        ).font(.headline)
      }
      Spacer()
      if !history {
        Button("Replace Screen Saver") {
          if let movie, let selected {
            plan = Plan(
              job: Transaction(scene: selected, source: movie.url, hash: movie.hash),
              restoring: false)
          }
        }.buttonStyle(.borderedProminent).controlSize(.large)
          .disabled(movie == nil || movie?.issue != nil || selected == nil)
      }
    }.padding(.horizontal, 20).frame(height: 68)
  }

  private func custom(_ scene: SceneFile) -> Bool {
    scene.suspicious || backups.contains { $0.key == scene.key }
  }

  private func scan() {
    selected = nil
    scenes = []
    do { backups = try Vault().list() } catch { message = error.localizedDescription }
    do { scenes = try Catalog.scan() } catch {
      message = "Could not read the Sonoma Aerial catalog.\n" + error.localizedDescription
    }
  }

  private func load(_ url: URL) {
    busy = "Checking video…"
    movie = nil
    completed = nil
    Task {
      defer { busy = "" }
      do { movie = try await Movie.inspect(url) } catch {
        message =
          "Could not read this video. Try a QuickTime MOV with H.264 or HEVC.\n"
          + error.localizedDescription
      }
    }
  }

  private func settings() {
    if !NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension")!)
    {
      message = "Open System Settings → Screen Saver."
    }
  }

  private func commit(_ action: Plan) {
    busy = "Backing up, installing and verifying…"
    completed = nil
    Task {
      defer {
        busy = ""
        scan()
      }
      do {
        try await Task.detached { try action.job.run() }.value
        let scene = action.job.scene
        completed = scene
        settings()
        message =
          "Video verified. Activation requires your selection.\n\nSystem Settings → Screen Saver → \(scene.name)\nSystemeinstellungen → Bildschirmschoner → \(scene.german)\n\nIf the old video still plays, select another scene and switch back."
      } catch { message = error.localizedDescription }
    }
  }
}

struct Thumbnail: View {
  let url: URL
  @State private var frame: CGImage?
  var body: some View {
    Color.secondary.opacity(0.1).aspectRatio(16 / 9, contentMode: .fit)
      .overlay {
        if let frame {
          Image(decorative: frame, scale: 1).resizable().scaledToFill()
        } else {
          Image(systemName: "film").foregroundStyle(.secondary)
        }
      }.clipShape(.rect(cornerRadius: 8))
      .task(id: url) { frame = try? await Movie.frame(url) }
  }
}

struct Confirmation: View {
  let plan: Plan
  let commit: () -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var reviewed = false
  var body: some View {
    let scene = plan.job.scene
    VStack(alignment: .leading, spacing: 15) {
      Text("\(plan.restoring ? "Restore" : "Replace") “\(scene.name)”?").font(.title2.bold())
      HStack {
        VStack {
          Thumbnail(url: scene.url)
          Text("Current video")
        }
        Image(systemName: "arrow.right")
        VStack {
          Thumbnail(url: plan.job.source)
          Text(plan.restoring ? "Saved version" : "New video")
        }
      }
      Text(scene.id).font(.callout.monospaced()).textSelection(.enabled)
      Text(
        "This file may already be customized. A verified backup will be kept. The change can affect all users and linked wallpapers."
      ).fixedSize(horizontal: false, vertical: true)
      Toggle("I checked the current video and destination.", isOn: $reviewed)
      HStack {
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Button(plan.restoring ? "Back Up & Restore" : "Back Up & Replace", action: commit)
          .buttonStyle(.borderedProminent).disabled(!reviewed)
      }
    }.padding(24).frame(width: 530)
  }
}
