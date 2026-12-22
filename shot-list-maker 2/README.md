<img src="Assets/ShotListMaker.png" width="96" alt="Shot List Maker icon">

# Shot List Maker

Turn a photo shoot's art deck, screenshots or typed notes into a plain-text folder list. Each shot gets one line. For example, `Girl in tub` becomes `Girl_in_tub`.

## Run on a Mac

Requires macOS 13 or later on Apple silicon or Intel. Unzip `Shot-List-Maker-1.0.1.zip`, drag **Shot List Maker** to Applications and open it. Drag it to the Dock to keep it handy. The app is signed locally and hasn't been notarized by Apple. If macOS blocks a downloaded copy, build from source on that Mac.

1. Drop or choose files, paste a screenshot, or type names one per line. Spaces in the names field become underscores as you type.
2. Check the staged files. Remove unwanted ones with × and set PDF page or PowerPoint slide ranges before pressing **GO**.
3. Follow the status alongside each file. Stop cancels reading. A file that stalls for 85 seconds times out so the batch can continue.
4. Review the names. Repeats and matching Vertical/Horizontal shots collapse into one entry. Adjust instructions and use **Run again** before making final edits.
5. Edit the result and save a UTF-8 .txt file.

## Instructions and limits

Instructions use local rules. Try `ignore page numbers`, `keep talent names`, `remove leading numbers`, `uppercase`, `skip lines containing wardrobe` or `only lines containing talent`. Separate rules with commas or new lines. The app flags unrecognized instructions. Review captions, names and unusual spellings before saving.

Everything runs on your Mac. No account, server, network connection or model download is required. The app uses macOS Vision for OCR and includes a simpler fallback for clear, high-contrast Latin text. PDFKit reads selectable text and scans pages that have no readable text. On mixed pages, text inside pictures may be missed. DOCX and PPTX support covers document and slide text only. For image-only slides, export to PDF first.

## Build and test

With Apple's Xcode Command Line Tools installed, run these commands from the project directory in a logged-in Mac session.

```sh
./build.sh test
./build.sh
```

The tests capture a sample shot list as a PNG, run it through the reader and compare the saved text. They also cover PDF ranges, damaged files, cancellation, timeouts and cleanup of shot names.

The build produces a universal app in `build/Release-1.0.1/` and a distributable `build/Shot-List-Maker-1.0.1.zip`. Keep the source in GitHub and attach the app ZIP separately to a release.
