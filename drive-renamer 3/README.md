<img src="Assets/DriveRenamer.png" width="96" alt="Drive Renamer">

# Drive Renamer 2.0

Rename a mounted external volume on a Mac. Keep its existing format and files. This version has no erase or formatting operation.

## Use

1. Unzip **Drive-Renamer-2.0.zip** and drag **Drive Renamer.app** into Applications. Quit the older **Drive Renamer Beta** if it is open. That older app includes formatting.
2. Connect an external drive and wait for its volume to appear in Finder. Unlock it first if necessary.
3. Select the volume in Drive Renamer. Enter a name and check the preview.
4. Leave **Add sequential numbers** on for names like Studio_001 and Studio_002, or turn it off to use exactly the name you entered.
5. Click **Rename drive** and wait for verification. Select the next volume when ready.

Use **Try 3 sample drives** for a rehearsal. Practice has its own counter. Live counters start at 001 in this edition, are stored per job on this Mac and advance only after a verified numbered rename.

## What it checks

Drive Renamer lists visible local external volumes mounted directly under /Volumes. A single physical drive can have several volumes. Only the selected volume gets a new name. Existing files, fixed-media SSDs and APFS are allowed. No partition scheme is required. Read-only or unverified volumes are blocked. Quit apps that depend on the old volume path before renaming, since paths saved by other software may need updating.

The app reads macOS volume properties, uses Disk Arbitration and IOKit to check the selected volume's identity, then sets the volume name using Foundation. It asks macOS to verify the new name. A failure holds the counter. Check Finder before retrying because a rename can succeed even when verification times out.

## Requirements and testing

Apple silicon, macOS 13 or later. The app is locally signed and has not been notarized by Apple. Physical drive testing is pending. The simulated checks cover external volume selection, numbered and exact names, device changes, duplicate names, failures and counter behavior.

With Xcode Command Line Tools installed, run these from this directory.

```sh
bash build.sh test
bash build.sh
```

The test build excludes the live rename implementation. The application ZIP is written to build/Drive-Renamer-2.0.zip.
