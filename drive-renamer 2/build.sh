#!/bin/bash
set -e
cd "$(dirname "$0")"
mkdir -p build
if [ "${1:-}" = test ]; then
  swiftc -swift-version 5 -D TESTING -O Sources/*.swift Tests/Verify.swift -o build/Verify
  build/Verify
  exit 0
fi
B="build/VolumeBeta/Drive Renamer Beta.app"
mkdir -p "$B/Contents/MacOS" "$B/Contents/Resources"
cat > "$B/Contents/Info.plist" <<'END'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>DriveRenamer</string>
<key>CFBundleName</key><string>Drive Renamer Beta</string>
<key>CFBundleIdentifier</key><string>com.greycatmedia.DriveRenamer.VolumeBeta</string>
<key>CFBundleIconFile</key><string>DriveRenamer.icns</string>
<key>NSRemovableVolumesUsageDescription</key><string>Check external drives for files before showing formatting options.</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundleShortVersionString</key><string>1.2</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
END

icons="build/DriveRenamer.iconset"
mkdir -p "$icons"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" Assets/DriveRenamer.png --out "$icons/icon_${size}x${size}.png" >/dev/null
  sips -z "$((size*2))" "$((size*2))" Assets/DriveRenamer.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
# Package the PNG representations directly, including Retina sizes.
/usr/bin/python3 - "$icons" "$B/Contents/Resources/DriveRenamer.icns" <<'PYICON'
import pathlib, struct, sys
def chunk(kind, data):
    return struct.pack(">4sI", kind.encode(), len(data)+8) + data
entries = []
for size, standard, retina in [(16,"icp4","ic11"), (32,"icp5","ic12"),
                               (128,"ic07","ic13"), (256,"ic08","ic14"), (512,"ic09","ic10")]:
    for suffix, kind in [("",standard),("@2x",retina)]:
        png = pathlib.Path(sys.argv[1], f"icon_{size}x{size}{suffix}.png")
        entries.append(chunk(kind, png.read_bytes()))
pathlib.Path(sys.argv[2]).write_bytes(chunk("icns", b"".join(entries)))
PYICON
for arch in arm64; do
  swiftc -swift-version 5 -target "$arch-apple-macosx13.0" -O Sources/*.swift -o "build/$arch"
done
cp build/arm64 "$B/Contents/MacOS/DriveRenamer"
codesign --force --sign - "$B"
codesign --verify --strict "$B"
ditto -c -k --keepParent "$B" build/Drive-Renamer-1.2-beta.zip
echo "Ready in build/Drive-Renamer-1.2-beta.zip"
