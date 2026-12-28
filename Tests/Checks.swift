import Foundation

@main
struct Checks {
  static func main() async throws {
    if CommandLine.arguments.contains("--scan") {
      let scenes = try Catalog.scan()
      print(scenes.count, "installed,", scenes.filter { $0.blocked == nil }.count, "eligible")
      for scene in scenes where scene.blocked != nil || scene.suspicious {
        print(scene.name, scene.blocked ?? "custom?")
      }
      if let url = scenes.first?.url { print(try await Movie.frame(url).width, "preview width") }
      return
    }
    // Use the physical working directory to match the installer's cd -P check.
    let root = URL(fileURLWithPath: files.currentDirectoryPath).appending(path: "build/\(UUID())")
    defer { try? files.removeItem(at: root) }
    let dir = root.appending(path: "4KSDR240FPS")
    let strings = root.appending(path: "TVIdleScreenStrings.bundle/en.lproj")
    for folder in [dir, strings] {
      try files.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    let id = UUID().uuidString
    let protected = UUID().uuidString
    let json = """
      {"categories":[],"assets":[{"id":"\(id)","localizedNameKey":"N"},{"id":"\(protected)","localizedNameKey":"T","accessibilityLabel":"Wildflowers"}]}
      """
    try Data(json.utf8).write(to: root.appending(path: "entries.json"))
    try PropertyListEncoder().encode(["N": "Coast", "T": "California’s Temblor Range"]).write(
      to: strings.appending(path: "Localizable.nocache.strings"))
    let dest = dir.appending(path: id + ".mov")
    let other = dir.appending(path: protected + ".mov")
    let downloads = root.appending(path: "user/Downloads")
    try files.createDirectory(at: downloads, withIntermediateDirectories: true)
    let input = downloads.appending(path: "O'Brien $test.mov")
    try Data("previous customization".utf8).write(to: dest)
    try Data("protected".utf8).write(to: other)
    try Data("new clip".utf8).write(to: input)
    try files.createSymbolicLink(at: root.appending(path: "alias"), withDestinationURL: dir)
    let scenes = try Catalog.scan(root)
    precondition(scenes.count == 2 && scenes.first?.blocked == "Protected scene")
    let target = scenes.last!
    precondition(target.blocked == nil && target.url.path == dest.path)
    let vault = Vault(root: root.appending(path: "vault"))
    let old = try digest(dest)
    let new = try digest(input)
    let original = try vault.save(target, expected: old)
    // Files can inherit a different group from the temporary directory.
    var fixture = stat()
    precondition(lstat(dest.path, &fixture) == 0)
    let script = Transaction.program
      .replacingOccurrences(
        of: customer.appending(path: "4KSDR240FPS").path,
        with: dir.path.replacingOccurrences(of: "'", with: "'\\''")
      )
      .replacingOccurrences(of: "0:755", with: "\(getuid()):755")
      .replacingOccurrences(of: "0:0:644", with: "\(getuid()):\(fixture.st_gid):644")
      .replacingOccurrences(of: "/usr/bin/sudo -u \"#$uid\" -- ", with: "")
    precondition(!script.contains(customer.path) && !script.contains("sudo"))
    func install(_ source: URL, _ before: Backup, _ hash: String, _ ok: Bool) throws {
      let p = Process()
      p.executableURL = URL(fileURLWithPath: "/bin/bash")
      p.arguments = [
        "-c", script, "test", dest.lastPathComponent, source.path, before.hash, hash,
        String(getuid()), before.url.path,
      ]
      try p.run()
      p.waitUntilExit()
      precondition((p.terminationStatus == 0) == ok)
    }
    let job = Transaction(scene: target, source: input, hash: new)
    var temporary: URL?
    try job.withStagedMovie(in: root) { staged in
      temporary = staged
      precondition(!staged.path.contains("/Downloads/"))
      // Simulate the installer losing access to the original after selection.
      try files.moveItem(at: input, to: root.appending(path: "moved.mov"))
      try install(staged, original, "bad", false)
      try install(staged, original, new, true)
      try install(staged, original, new, false)
    }
    precondition(!files.fileExists(atPath: temporary!.deletingLastPathComponent().path))
    do {
      try Transaction(scene: target, source: original.url, hash: new).withStagedMovie(in: root) {
        _ in
        preconditionFailure("Accepted an invalid checksum")
      }
      preconditionFailure("Expected staging to fail")
    } catch is Failure {}

    let current = try vault.save(target, expected: new)
    try Transaction(scene: target, source: original.url, hash: old).withStagedMovie(in: root) {
      try install($0, current, old, true)
    }
    let restored = try digest(dest)
    let saved = try vault.list()
    let untouched = try Data(contentsOf: other)
    precondition(restored == old && saved.count == 2 && untouched == Data("protected".utf8))
    let chosen = saved.first { $0.hash == old }!
    let folder = chosen.url.deletingLastPathComponent()
    let extra = folder.appending(path: "personal.txt")
    try Data("keep".utf8).write(to: extra)
    do {
      try vault.trash(chosen) { _ in preconditionFailure("Moved unrelated files") }
      preconditionFailure("Expected rejection")
    } catch is Failure {}
    try files.removeItem(at: extra)
    let trash = root.appending(path: "MockTrash")
    try vault.trash(chosen) { try files.moveItem(at: $0, to: trash) }
    let remaining = try vault.list()
    let installed = try digest(dest)
    precondition(remaining.count == 1 && remaining.first?.hash == new && installed == old)
    try files.moveItem(at: trash, to: folder)
    let recovered = try vault.list()
    precondition(recovered.count == 2 && recovered.contains { $0.id == chosen.id })
    try files.removeItem(at: dest)
    try files.createSymbolicLink(at: dest, withDestinationURL: other)
    let unsafe = try Catalog.scan(root)
    precondition(unsafe.allSatisfy { $0.blocked != nil })
    print(
      "PASS — selective trash and recovery, Downloads staging, cleanup, catalog, protection, backup, mismatch, replacement, stale target, restore, symlink"
    )
  }
}
