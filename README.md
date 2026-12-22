[README.md](https://github.com/user-attachments/files/36735599/README.md)
# GCM-tools
production utilities and digital technician workflow tools
# Grey Cat Media · Digital Tech Tools

**Three offline tools for commercial stills photography**  
Built by Phoebe Solomon, digital technician and photo systems consultant at Grey Cat Media.

I built these tools for the work that happens around the camera. A client sends a revised deck just before call time. A photographer switches camera systems. Three identical drives arrive on the cart and each needs a unique name. These are the jobs I wanted to make easier to do consistently, even on location without Wi-Fi.

> **Testing in progress.** The features and compatibility listed here still need verification on real shoots.

| I need to… | Tool | Intended platform |
| --- | --- | --- |
| Find a buried camera setting or set up wireless tethering | Camera Menu Index | Web browser |
| Turn an art deck into a list of folder names | Shot List Maker | macOS 13+ · Intel or Apple silicon |
| Rehearse naming and formatting new drives | Drive Renamer · **Beta** | macOS 13+ · Apple silicon |

## Camera Menu Index

Choose a camera, switch between stills and movies, and browse the menu tree or describe what you're trying to do. Try `silent shutter` to see the path through the camera menus. The index uses local keywords and curated instructions.

The index includes menu entries for the Canon EOS R5 Mark II (default), Canon EOS R5, Canon EOS R6 Mark II, Sony α7R V and Fujifilm GFX100 II. It also includes draft Capture One wireless setup notes for the R5 Mark II, α7R V and GFX100 II.

**To run it**, open `index.html` in the `camera-menu-index` folder on GitHub, click **Download raw file** and double-click the saved `index.html`. Seeing code on GitHub is normal. The whole app is in that file.

The index works offline. Manufacturer manuals require internet access. Menu availability can change with firmware, lens and shooting mode. Test wireless transfers on the actual camera and computer before a shoot.

## Shot List Maker

**Version 1.0.1**

Drop in a PDF deck, screenshots or photos, or paste a list of names. Choose the pages you want and press **GO**. The app reads the files locally, combines duplicate shots and gives you an editable list to save as a plain-text file.

| From the deck | Saved in the .txt file |
| --- | --- |
| Girl in tub — Vertical<br>Girl in tub — Horizontal | `Girl_in_tub` |
| Dog in pool | `Dog_in_pool` |
| Talent 6 with product | `Talent_6_with_product` |

Spaces become underscores as you type. Review the results before creating folders, especially talent names and product codes. The app exports one name per line for use in a folder-creation utility.

PDFKit extracts selectable text. Apple Vision handles image recognition, with a local fallback for clear printed text. DOCX and PPTX support covers embedded text. Export image-heavy slides to PDF first.

## Drive Renamer

> [!WARNING]
> **Beta · Simulated testing only.** Live formatting permanently erases the selected volume. Keep client drives, cards and backups disconnected. Use **Try 3 sample drives** to explore the workflow without touching real media.

**Version 1.2 beta**

Enter a job name and select drives in the order you want them numbered. For a job called `Studio`, the preview shows `Studio_001`, `Studio_002` and `Studio_003`. Each drive needs its own confirmation. The counter advances only after the app verifies the result.

Live mode is intended for **brand-new, empty external drives only**. It formats one eligible data partition as Mac OS Extended (Journaled), preserving the existing GUID partition map. The app checks the drive and partition identity again before formatting. It requires a checkbox and a typed confirmation.

The beta blocks fixed-media SSDs, APFS volumes and drives it cannot verify. These checks cannot prove a drive is new or guarantee protection against every device change. Physical hardware validation is still pending.

## Install the Mac apps

Look for the **application ZIP** in the relevant app folder or in the repository's **Releases** section.

| App | Application ZIP | After extraction |
| --- | --- | --- |
| Shot List Maker | `Shot-List-Maker-1.0.1.zip` | `Shot List Maker.app` |
| Drive Renamer | `Drive-Renamer-1.2-beta.zip` | `Drive Renamer Beta.app` |

1. Download the application ZIP and double-click it in Finder.
2. Drag the extracted app into **Applications**.
3. Open the app. To keep it handy, drag it from Applications to the Dock.

If you see `Sources`, `Tests` and `build.sh`, you have the source code. Look for the application ZIP listed above or build from source. Both Mac apps are locally signed and have not been notarized by Apple. macOS may block a downloaded copy.

## Build and test

Run each command from the indicated project folder. The Mac projects use Apple's Xcode Command Line Tools. The camera index uses Node.js 20 or later. No third-party packages are required.

| Project folder | Run checks | Build |
| --- | --- | --- |
| camera-menu-index | `node test.mjs` | `node build.mjs` |
| shot-list-maker | `bash build.sh test` | `bash build.sh` |
| drive-renamer | `bash build.sh test` | `bash build.sh` |

The camera build regenerates `index.html`. The Mac builds place their application ZIPs in each project's `build/` folder. Drive Renamer's test build excludes the real formatting command.

## Privacy and feedback

The tools run locally without an account or a cloud service. Shot List Maker processes client material on your Mac. If you report a problem, include the app version, macOS or browser version, and steps to reproduce it. For camera issues, include the body, firmware and shooting mode. Use fictional shot names and sample files to protect client work.
