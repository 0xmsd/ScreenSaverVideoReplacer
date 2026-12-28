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

Run `./test.sh` for isolated tests. Run `./test.sh --scan` for a read-only check on a Mac with downloaded Aerials. See [the test plan](../TESTING.md) for coverage and manual checks.

## License

[MIT](../LICENSE). The app and source distribution do not include Apple video files.
