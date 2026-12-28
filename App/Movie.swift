import AVFoundation

struct Movie {
  let url: URL
  let details: String
  let image: CGImage
  let hash: String
  let issue: String?

  static func frame(_ url: URL, seconds: Double = 1) async throws -> CGImage {
    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
    generator.maximumSize = CGSize(width: 560, height: 350)
    generator.appliesPreferredTrackTransform = true
    return try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600)).image
  }

  static func inspect(_ url: URL) async throws -> Movie {
    let asset = AVURLAsset(url: url)
    guard url.isFileURL, try await asset.load(.isPlayable),
      let track = try await asset.loadTracks(withMediaType: .video).first,
      let format = try await track.load(.formatDescriptions).first
    else {
      throw Failure("Choose a playable local video. Try exporting it in QuickTime Player.")
    }
    let duration = try await asset.load(.duration).seconds
    let (size, fps, transform) = try await track.load(
      .naturalSize, .nominalFrameRate, .preferredTransform)
    let display = size.applying(transform)
    let w = Int(abs(display.width))
    let h = Int(abs(display.height))
    let codec = CMFormatDescriptionGetMediaSubType(format)
    let label =
      codec == kCMVideoCodecType_HEVC
      ? "HEVC" : codec == kCMVideoCodecType_H264 ? "H.264" : "Other codec"
    guard duration.isFinite, duration > 0 else {
      throw Failure("The video needs a finite, positive duration.")
    }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let header = try handle.read(upToCount: 12) ?? Data()
    let mov = header.suffix(8) == Data("ftypqt  ".utf8)
    let issue: String?
    if !mov || label == "Other codec" {
      issue =
        "Export a QuickTime MOV with H.264 or HEVC using QuickTime Player → File → Export As → 1080p."
    } else if w < 1280 || h < 720 || w > 3840 || h > 2160 || w <= h || !(23...60.1).contains(fps)
      || duration < 1
    {
      issue =
        "Use a landscape video from 1280 × 720 to 3840 × 2160, at 23–60 fps, at least one second long."
    } else {
      issue = nil
    }
    let details = String(
      format: "%d:%02d   ·   %d × %d   ·   %.2f fps   ·   %@ / %@", Int(duration) / 60,
      Int(duration) % 60, w, h, fps, mov ? "MOV" : url.pathExtension.uppercased(), label)
    return Movie(
      url: url, details: details, image: try await frame(url, seconds: min(duration / 3, 2)),
      hash: try digest(url), issue: issue)
  }
}
