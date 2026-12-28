# Test plan

Use a disposable Sonoma test Mac or VM for administrator and playback tests. Take a snapshot first. Keep personal videos out of the repository.

## Automated

- Run `./build.sh` and check both architectures and local signature.
- Run `./test.sh`. It simulates a Downloads file becoming unavailable after staging, checks temporary cleanup and rejects an incorrect checksum. It builds a synthetic catalog under build/, checks localized protection, saves and verifies two backup generations, rejects mismatched hashes and stale targets, replaces and restores one fixture, and rejects a symlink. It runs the installation script with a fixture path, local ownership and unprivileged reads. It never requests elevation.
- Run `./test.sh --scan` to print the local catalog summary and decode one thumbnail without writing to the catalog.

## Manual

1. Launch with and without downloaded scenes. Check German names against Settings, search by ID, and compare the actual preview with the file. Verify that locked and unknown entries cannot be selected.
2. Browse and drop a valid landscape MOV, a renamed MP4, a portrait movie, and corrupt data. Check dimensions, duration, codec, frame rate, instructions and disabled actions. Confirm the input remains unchanged.
3. Cancel confirmation, then cancel macOS authorization. Confirm the target and catalog hashes are unchanged. Test a read-only backup volume or insufficient disk space. Installation must stop.
4. On the disposable machine, record file hashes, ownership and mode. Install one test movie. Check that only the chosen file changed and that its bytes match the source. Verify permissions, backup contents and settings navigation.
5. Select the displayed scene and preview it. Switch away and back if playback is cached. Check that the app never claims automatic activation.
6. Restore the first backup and compare its hash with the initial target. Restore the second backup to undo the restore. Corrupt a test backup and verify that restoration fails before replacement.
7. For release builds, check Gatekeeper and notarization on a clean Mac. Repeat playback on each supported macOS version before advertising compatibility.

8. Create two test backups. Cancel the trash prompt and confirm both remain. Move one backup to Trash and verify the installed file and remaining backup. Check the last-backup warning, cancel, then use Finder’s Put Back and scan again.
