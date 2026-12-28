import CryptoKit
import Foundation

struct Failure: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

let files = FileManager.default
let customer = URL(
  fileURLWithPath: "/Library/Application Support/com.apple.idleassetsd/Customer", isDirectory: true)

func digest(_ url: URL) throws -> String {
  let file = try FileHandle(forReadingFrom: url)
  defer { try? file.close() }
  var hash = SHA256()
  while let chunk = try file.read(upToCount: 1_048_576), !chunk.isEmpty { hash.update(data: chunk) }
  return hash.finalize().map { String(format: "%02x", $0) }.joined()
}

struct SceneFile: Identifiable {
  let url: URL
  let name, category, german: String
  let blocked: String?
  let suspicious: Bool
  let stamp: String
  var id: String { url.path }
  var key: String {
    url.deletingLastPathComponent().lastPathComponent + "/" + url.lastPathComponent
  }
  var shortID: String { String(url.lastPathComponent.prefix(8)) }
}

struct Catalog: Decodable {
  struct Entry: Decodable {
    let id: String
    let localizedNameKey, accessibilityLabel: String?
    let categories: [String]?
  }
  let assets, categories: [Entry]

  static func scan(_ root: URL = customer) throws -> [SceneFile] {
    let catalog = try JSONDecoder().decode(
      Self.self, from: Data(contentsOf: root.appending(path: "entries.json")))
    func names(_ language: String) -> [String: String] {
      let path = root.appending(
        path: "TVIdleScreenStrings.bundle/\(language).lproj/Localizable.nocache.strings")
      return
        (try? PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: path)))
        ?? [:]
    }
    let en = names("en")
    let de = names("de")
    let entries = Dictionary(grouping: catalog.assets, by: { $0.id.uppercased() })
    var result = [SceneFile]()
    for dir in try files.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
      // Foundation may spell /private/tmp as /tmp. Check the directory entry itself.
      var directory = stat()
      guard lstat(dir.path, &directory) == 0, directory.st_mode & S_IFMT == S_IFDIR
      else { continue }
      for url in try files.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
      where url.pathExtension.lowercased() == "mov" {
        let code = url.deletingPathExtension().lastPathComponent
        let matches = entries[code.uppercased()] ?? []
        let entry = matches.first
        let key = entry?.localizedNameKey ?? ""
        let name = en[key] ?? entry?.accessibilityLabel ?? "Unknown scene"
        let catKey =
          catalog.categories.first { $0.id == entry?.categories?.first }?.localizedNameKey ?? ""
        var info = stat()
        let valid =
          lstat(url.path, &info) == 0 && info.st_mode & S_IFMT == S_IFREG && info.st_nlink == 1
        let stamp =
          "\(info.st_ino)-\(info.st_size)-\(info.st_mtimespec.tv_sec)-\(info.st_mtimespec.tv_nsec)"
        let blocked: String?
        if [name, de[key] ?? "", entry?.accessibilityLabel ?? ""].contains(where: {
          $0.localizedCaseInsensitiveContains("temblor")
        }) {
          blocked = "Protected scene"
        } else if matches.count != 1 || en[key] == nil || UUID(uuidString: code)?.uuidString != code
        {
          blocked = "Unverified identity"
        } else if !valid || info.st_size == 0 || info.st_flags != 0
          || !files.isReadableFile(atPath: url.path)
        {
          blocked = "Locked or unsafe file"
        } else if dir.lastPathComponent != "4KSDR240FPS" || url.pathExtension != "mov"
          || (root == customer
            && (info.st_uid != 0 || info.st_gid != 0 || info.st_mode & 0o7777 != 0o644))
        {
          blocked = "Unsupported variant or permissions"
        } else {
          blocked = nil
        }
        let custom =
          info.st_size < 50_000_000
          || getxattr(url.path, "com.apple.quarantine", nil, 0, 0, XATTR_NOFOLLOW) >= 0
        result.append(
          SceneFile(
            url: url, name: name, category: en[catKey] ?? "Aerial",
            german: de[key] ?? name, blocked: blocked, suspicious: custom, stamp: stamp))
      }
    }
    return result.sorted { ($0.name, $0.id) < ($1.name, $1.id) }
  }
}
