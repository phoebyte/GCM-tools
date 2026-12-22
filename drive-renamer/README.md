<img src="Assets/DriveRenamer.png" width="96" alt="Drive Renamer">

# Drive Renamer

A local Mac app for preparing **brand new, unused external drives only**. Requires Apple silicon and macOS 13 or newer. This is a preview. The workflow has been tested with simulated drives only.

**Formatting erases the entire physical disk, including every partition.** Disconnect client drives, cards and backups before using this app. Never rely on the app to establish whether a disk is new.

## Try it first

Unzip Drive-Renamer.zip and open Drive Renamer. The build is locally signed and has not been Apple-notarized. Choose **Try 3 sample drives** to rehearse both warnings without touching hardware. Practice uses a separate counter.

## Prepare a job

1. Enter a job name. Select drives in the order you want numbered. Check the preview for each one. For identical models, connect one at a time.
2. Choose **Review next drive**. Check the current name, device ID, capacity and model against the physical drive. Cancel if uncertain.
3. Confirm that the drive is brand new. At the second warning, type the exact phrase shown for that disk. The final erase button asks macOS to repartition the entire disk with a GUID partition map and Mac OS Extended (Journaled).
4. Leave the drive connected and keep the app open until verification finishes. Review each subsequent drive separately. Eject finished drives in Finder.

A successful verification advances the local counter for that job name, from 001 through 999. A failed verification holds the number even if formatting already took place. Inspect the drive in Disk Utility before doing anything else. Counters are local to each Mac.

## Limits

Drive discovery uses macOS diskutil and IOKit. This version targets a single full-size mounted ExFAT, FAT or HFS+ data partition on a writable external physical disk. It skips internal, unverified, multi-data-partition, APFS, raw and already-numbered drives. Some adapters or factory layouts may be blocked. Factory files can also prevent formatting. Do not remove files just to bypass a warning.

The root directory check allows common macOS metadata, including Spotlight, filesystem events, Finder metadata and Trash. It checks the current user's Trash when visible. Other accounts, hidden metadata, EFI contents and prior use cannot be ruled out. Device identity is rechecked immediately before the format command. Never swap or disconnect a disk during preparation.

## Build

With Xcode Command Line Tools on an Apple silicon Mac, run `./build.sh test` and then `./build.sh`. The test executable excludes the formatting function. The app ZIP appears in `build/`. No external packages or online services are required.
