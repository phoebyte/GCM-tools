<img src="Assets/DriveRenamer.png" width="96" alt="Drive Renamer">

# Drive Renamer 1.2 beta

Prepare brand new, empty external volumes for a shoot. Enter a job name and select drives in order to preview Job_001, Job_002 and Job_003. Each real operation formats one existing data partition as Mac OS Extended (Journaled) and gives it the next name. The GUID partition map is retained.

**Real formatting permanently erases data. This beta has only been tested with simulated devices. Keep it away from production media.** Never connect client drives, cards or backups during preparation. Disconnect unrelated storage before starting. If you cannot identify a specific physical device, cancel.

## Try it

On Apple silicon and macOS 13 or newer, unzip Drive-Renamer-1.2-beta.zip. The app is signed locally and has not been Apple-notarized. It has a separate bundle ID and counter from older editions. Check the next number before starting a job.

1. Click **Try 3 sample drives** to rehearse both warnings and numbering. Practice uses simulated drives and an independent counter.
2. In live mode, connecting a drive starts inspection only. Choose eligible volumes in the desired order. For identical devices, connect one at a time.
3. Review the model, size, current volume, partition identifier, UUID and proposed name. Confirm the physical device is brand new and unused. An empty directory cannot prove this.
4. A second warning requires the exact displayed phrase and a separate final click. Never unplug, swap or write to drives while preparing them. Keep the app open.
5. Only a verified result advances the job counter. Failure clears the queue. The volume may already be erased even if verification failed. Inspect it in Disk Utility before doing anything else. There is no automatic retry. Eject finished drives in Finder.

## Compatibility and safeguards

The app requires an internally booted Mac and a verifiable USB or Thunderbolt external physical device that reports both ejectable and removable. Fixed-media SSDs, adapters with incomplete metadata, APFS, unpartitioned and MBR devices are blocked. The existing GUID map must have one supported mounted writable data partition covering at least 95% of capacity and at most one EFI partition. The data volume must be FAT, ExFAT or HFS+ with a verifiable partition UUID and volume UUID. There is no whole-disk fallback.

Device checks use diskutil, Disk Arbitration and IOKit. The app checks the volume root for unexpected files, including hidden items. It allows standard Spotlight, filesystem event and Finder metadata. Trash must be absent or readable and empty, with no user subdirectories. Existing numbered names are blocked. Neither metadata contents nor past use can be established by these checks.

Immediately before formatting, the app repeats inspection and checks the partition UUID, mounted volume, parent device, registry identifiers and name availability. Only a GPT partition UUID is passed to the formatting command. The app never requests administrator elevation. It does not provide an OS-enforced guarantee against internal disk access. Identity checks and formatting are separate operations. Concurrent changes, cloned identifiers and inaccurate hardware metadata remain risks.

## Build and tests

With Xcode Command Line Tools installed, open Terminal in the `drive-renamer` folder and run `bash build.sh test` and `bash build.sh`. The test build excludes the real formatter and uses simulated callbacks. The ZIP is in `build/Drive-Renamer-1.2-beta.zip`. Before distribution, validate detection and verification on actual hardware using only empty, disposable media in a controlled setup.

## Release checklist

- Keep this folder at `GCM-tools/drive-renamer/`. Replace the previous source folder as a unit so the new Identity and Preparation files are included.
- Run the simulated tests and build from the same revision on macOS. Verify the extracted app with `codesign --verify --deep --strict "Drive Renamer Beta.app"`.
- For private testing, attach the intact app ZIP to a GitHub pre-release tagged `drive-renamer-v1.2-beta`. Include the simulation-only warning, Mac requirements and known limits above.
- Keep the beta private pending controlled hardware testing. Record the Mac, macOS version, drive model, adapter, partition layout and verification result. Never use production storage for testing.
