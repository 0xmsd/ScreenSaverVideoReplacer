import Foundation

struct Backup: Identifiable {
  let url: URL
  let key: String
  let date: Date
  var id: String { url.path }
  var hash: String { url.deletingPathExtension().lastPathComponent }
}

struct Vault {
  var root = files.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appending(path: "ScreenSaver Video Replacer/Backups")

  func list() throws -> [Backup] {
    guard files.fileExists(atPath: root.path) else { return [] }
    return try files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil).compactMap {
      folder in
      guard UUID(uuidString: folder.lastPathComponent) != nil,
        let attrs = try? folder.resourceValues(forKeys: [.creationDateKey, .isSymbolicLinkKey]),
        attrs.isSymbolicLink == false, let date = attrs.creationDate,
        let meta = try? Data(contentsOf: folder.appending(path: "scene.json")),
        let record = try? JSONDecoder().decode([String: String].self, from: meta),
        let key = record["key"], let hash = record["sha256"],
        hash.count == 64, hash.allSatisfy(\.isHexDigit)
      else { return nil }
      return Backup(url: folder.appending(path: hash + ".mov"), key: key, date: date)
    }.sorted { $0.date > $1.date }
  }

  func trash(
    _ backup: Backup,
    move: (URL) throws -> Void = {
      try files.trashItem(at: $0, resultingItemURL: nil)
    }
  ) throws {
    let folder = backup.url.deletingLastPathComponent()
    guard
      try list().contains(where: {
        $0.id == backup.id && $0.key == backup.key && $0.date == backup.date
      })
    else {
      throw Failure("This backup changed. Scan again before moving it to Trash.")
    }
    let contents = try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    let allowed = [backup.url.lastPathComponent, "scene.json", ".DS_Store"]
    guard
      try contents.allSatisfy({
        let info = try $0.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        return allowed.contains($0.lastPathComponent) && info.isRegularFile == true
          && info.isSymbolicLink == false
      })
    else {
      throw Failure("This folder contains unexpected items. Review it in Finder first.")
    }
    try move(folder)
  }

  func save(_ target: SceneFile, expected: String) throws -> Backup {
    let folder = root.appending(path: UUID().uuidString)
    try files.createDirectory(
      at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let copy = folder.appending(path: expected + ".mov")
    try files.copyItem(at: target.url, to: copy)
    guard try digest(copy) == expected else {
      throw Failure("Backup verification failed. Scan again.")
    }
    try JSONEncoder().encode(["key": target.key, "sha256": expected])
      .write(to: folder.appending(path: "scene.json"), options: .atomic)
    return Backup(url: copy, key: target.key, date: Date())
  }
}

struct Transaction {
  let scene: SceneFile
  let source: URL
  let hash: String

  func run() throws {
    guard scene.blocked == nil, let fresh = try Catalog.scan().first(where: { $0.id == scene.id }),
      fresh.blocked == nil, fresh.stamp == scene.stamp, fresh.name == scene.name
    else {
      throw Failure("The scene changed or is protected. Scan again.")
    }
    let old = try digest(scene.url)
    guard old != hash else { throw Failure("This video is already installed.") }
    try withStagedMovie { staged in
      let backup = try Vault().save(scene, expected: old)
      let arguments = [
        scene.url.lastPathComponent, staged.path, old, hash, String(getuid()), backup.url.path,
      ]
      try Self.authorize(arguments)
    }
    guard try digest(scene.url) == hash else {
      throw Failure("Could not verify the installed file. Check Backups before continuing.")
    }
  }

  // The app has access to the picked file. A separate authorization process may
  // be unable to reopen it in Downloads, Desktop or Documents.
  func withStagedMovie(in base: URL = files.temporaryDirectory, perform: (URL) throws -> Void)
    throws
  {
    let folder = base.appending(path: "svr-" + UUID().uuidString)
    try files.createDirectory(
      at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? files.removeItem(at: folder) }
    let movie = folder.appending(path: "input.mov")
    do {
      // Write bytes only. Do not copy source links, ACLs or extended attributes.
      let input = try FileHandle(forReadingFrom: source)
      defer { try? input.close() }
      guard
        files.createFile(atPath: movie.path, contents: nil, attributes: [.posixPermissions: 0o600])
      else { throw Failure("Could not create a temporary movie.") }
      let output = try FileHandle(forWritingTo: movie)
      defer { try? output.close() }
      while let chunk = try input.read(upToCount: 1_048_576), !chunk.isEmpty {
        try output.write(contentsOf: chunk)
      }
      try output.synchronize()
    } catch {
      throw Failure(
        "Could not prepare the movie. Check free space and select the file again. No scene was changed.\n"
          + error.localizedDescription)
    }
    guard try digest(movie) == hash else {
      throw Failure("The video changed or the backup is damaged. No scene was changed.")
    }
    try perform(movie)
  }

  // Only the fixed program runs as administrator. AppleScript quotes each argument separately.
  static func authorize(_ arguments: [String]) throws {
    let script = """
      on run argv
          set cmd to "/bin/bash -c " & quoted form of (item 1 of argv) & " svr"
          repeat with i from 2 to count of argv
              set cmd to cmd & " " & quoted form of (item i of argv)
          end repeat
          do shell script cmd with administrator privileges
      end run
      """
    let task = Process()
    let errors = Pipe()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    task.arguments = ["-e", script, "--", program] + arguments
    task.standardError = errors
    try task.run()
    let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    task.waitUntilExit()
    guard task.terminationStatus == 0 else {
      if message.contains("-128") {
        throw Failure("Authorization canceled. Your backup is available.")
      }
      if message.contains("SVR_READ_FAILED") {
        throw Failure(
          "Could not read the temporary movie or backup. No scene was changed. Your backup is available."
        )
      }
      throw Failure("Installation could not be confirmed. Check Backups.\n" + message)
    }
  }

  static let program = #"""
    set -euo pipefail
    export PATH=/usr/bin:/bin:/usr/sbin:/sbin
    umask 077
    dir='/Library/Application Support/com.apple.idleassetsd/Customer/4KSDR240FPS'
    [[ $1 =~ ^[A-F0-9]{8}-([A-F0-9]{4}-){3}[A-F0-9]{12}\.mov$ ]] || exit 1
    [[ $5 =~ ^[1-9][0-9]*$ ]] || exit 1
    cd -P "$dir"
    [[ $PWD == "$dir" && $(stat -f '%u:%Lp' .) == 0:755 ]] || exit 1
    dest="$dir/$1"
    check() {
        [[ ! -L "$dest" && -f "$dest" && $(stat -f '%u:%g:%Lp:%Sf:%l' "$dest") == 0:0:644:-:1 ]] || exit 1
    }
    sha() { /usr/bin/openssl dgst -sha256 -r | cut -d' ' -f1; }
    uid=$5
    read_user() {
        /usr/bin/sudo -u "#$uid" -- /bin/cat "$1" || { echo SVR_READ_FAILED >&2; return 1; }
    }
    check
    work=$(mktemp -d "$dir/.svr.XXXXXXXX")
    trap 'rm -f "$work/new" "$work/old"; rmdir "$work"' EXIT
    cp -p "$dest" "$work/new"
    read_user "$2" > "$work/new" || exit 1
    [[ $(sha < "$work/new") == "$4" ]] || exit 1
    saved=$(read_user "$6" | sha) || exit 1
    [[ $saved == "$3" ]] || exit 1
    check
    ln "$dest" "$work/old"
    [[ $(sha < "$work/old") == "$3" && "$dest" -ef "$work/old" ]] || exit 1
    mv -f "$work/new" "$dest"
    if [[ $(sha < "$dest") != "$4" ]]; then
        mv -f "$work/old" "$dest" || { trap - EXIT; echo "Recovery copy in $work" >&2; exit 1; }
        exit 1
    fi
    """#
}
