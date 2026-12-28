# ScreenSaver Video Replacer

A native SwiftUI utility for choosing one downloaded Apple Aerial scene and replacing its video with a local QuickTime movie. Built for macOS Sonoma 14 and later. No account, external encoder, or network access required.

**[Download v0.1.2 Beta for macOS](https://github.com/0xmsd/ScreenSaverVideoReplacer/releases/download/v0.1.2-beta/ScreenSaverVideoReplacer.zip)** · [Release notes and checksum](https://github.com/0xmsd/ScreenSaverVideoReplacer/releases/tag/v0.1.2-beta)

Apple silicon and Intel · macOS 14+ · English interface

Unzip the download and move **ScreenSaver Video Replacer** to Applications. The beta is ad hoc signed and has no Apple notarization. Gatekeeper may block it. You can also [build it locally with Xcode](#build-and-run).

![ScreenSaver Video Replacer showing the video drop area and installed Apple Aerial previews](docs/main-window.png)

**Before you replace a scene.** The app changes a shared Apple-managed file. All users and wallpapers using that scene can be affected. macOS may replace or remove downloaded assets. The Sonoma catalog layout and scene playback can change across OS releases.

## Use

1. Drag in a local movie or choose **Browse**. The app reads its metadata and decodes a preview with AVFoundation.
2. Select a downloaded scene. Search by English or German name, category, or file ID. Previews come from the installed files. If the grid is empty, download an Aerial in System Settings and click **Scan again**.
3. Choose **Replace Screen Saver**, compare the two previews, and check the full destination path. Confirm only if you recognize it. macOS requests administrator approval after backup verification.
4. In **System Settings → Screen Saver**, choose the scene named in the result. German users see the corresponding name under **Systemeinstellungen → Bildschirmschoner**. If the old video still plays, switch to another scene and back.

The app opens the Sonoma settings pane after verification. It cannot reliably select a specific scene through a documented API or verify playback. It leaves the per-display and per-Space settings store alone and never restarts system processes.

### Video requirements

Use a QuickTime MOV with the QuickTime major brand and a playable H.264 or HEVC video track. The app accepts landscape footage from 1280 × 720 to 3840 × 2160 at 23–60 fps, at least one second long. These are conservative input checks for custom clips. They do not guarantee Aerial playback. For other formats, try QuickTime Player → File → Export As → 1080p. Save a separate copy. Renaming an MP4 does not convert it.

### Backups and recovery

**Backups → Restore** saves the current file before restoring a previous version. The first backup contains whatever was installed, including an earlier customization. The app cannot reconstruct a lost Apple original. Backups remain in the current user's home directory until explicitly removed.

```
~/Library/Application Support/ScreenSaver Video Replacer/Backups/
```

To remove one version, click its trash icon in **Backups**, check the scene and timestamp, then choose **Move to Trash**. This moves the complete backup folder and leaves the installed scene untouched. Before emptying Trash, you can use Finder’s **Put Back** on the folder and click **Scan again**.

Each folder contains a movie named by SHA-256 and a scene.json record. Use **Show in Finder** to export a copy. Keep both files together. If a target is missing, locked or no longer recognized, automatic restore is disabled. Save a separate copy before downloading the same scene again. Canceled operations may leave a valid backup.

### Write safeguards

- Reads entries.json and English/German TVIdleScreenStrings under /Library/Application Support/com.apple.idleassetsd/Customer. Resolves UUIDs at runtime. The localized scene name can differ from the accessibility label.
- Supports writes only to recognized single-link, regular, unflagged root-owned 0644 movies in the Sonoma 4KSDR240FPS directory. Protects Temblor Range by name. Small files, quarantined files and previous backups trigger customization warnings. No heuristic can identify every prior edit.
- Uses AppleScript administrator authorization for a single fixed operation with individually quoted parameters. No persistent helper or SIP changes. The app prepares a private temporary copy and verifies its checksum before authorization. The installer reads that copy and the backup under the requesting user's identity, so it never needs to reopen the picked file in Downloads. Allow space for both staging and backup. Managed Macs and privacy controls may deny access.
- Rechecks the target, hashes the backup and staged file, copies permissions and metadata with cp -p, and renames on the same volume. A temporary hard link allows rollback on an immediate checksum mismatch. The app checks the result independently. Backups protect against later changes and interruption. Avoid concurrent changes.

## Build and run

Use Xcode 16.2 or newer. Open ScreenSaverVideoReplacer.xcodeproj, choose the ScreenSaverVideoReplacer scheme and My Mac, then press Command-R. Local builds use ad hoc signing.

For a universal Release build, run `./build.sh`. Find the app and ZIP in build/. Open the app directly or copy it to Applications.

For public distribution, set a unique bundle ID, select your Apple Developer team and Developer ID Application signing, keep hardened runtime enabled, then use Product → Archive → Distribute App → Developer ID. Submit for notarization and export the notarized app. Verify with `spctl --assess --type execute --verbose` and package the exported app using Finder's Compress action. The local ZIP has no Developer ID signature or notarization.

## Testing

Run `./test.sh` for isolated tests. Run `./test.sh --scan` for a read-only check on a Mac with downloaded Aerials. See [the test plan](TESTING.md) for coverage and manual checks.

## License

[MIT](LICENSE). The app and source distribution do not include Apple video files.
