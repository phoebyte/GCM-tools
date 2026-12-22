#!/bin/bash
set -e
cd "$(dirname "$0")"
mkdir -p build
if [ "${1:-}" = test ]; then
  swiftc -swift-version 5 -D TESTING -O Sources/*.swift Tests/Verify.swift -o build/Verify
  build/Verify --verify
  exit 0
fi
B="build/Release-1.0.1/Shot List Maker.app"
mkdir -p "$B/Contents/MacOS" "$B/Contents/Resources"
cat > "$B/Contents/Info.plist" <<'END'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ShotListMaker</string>
<key>CFBundleName</key><string>Shot List Maker</string>
<key>CFBundleIdentifier</key><string>com.greycatmedia.ShotListMaker</string>
<key>CFBundleIconFile</key><string>ShotListMaker.icns</string>
<key>CFBundleVersion</key><string>3</string>
<key>CFBundleShortVersionString</key><string>1.0.1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
END

icons="build/ShotListMaker.iconset"
mkdir -p "$icons"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" Assets/ShotListMaker.png --out "$icons/icon_${size}x${size}.png" >/dev/null
  sips -z "$((size*2))" "$((size*2))" Assets/ShotListMaker.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
# Package the PNG representations directly, including Retina sizes.
/usr/bin/python3 - "$icons" "$B/Contents/Resources/ShotListMaker.icns" <<'PYICON'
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
for arch in arm64 x86_64; do
  swiftc -swift-version 5 -target "$arch-apple-macosx13.0" -O Sources/*.swift -o "build/$arch"
done
lipo -create build/arm64 build/x86_64 -output "$B/Contents/MacOS/ShotListMaker"
codesign --force --sign - "$B"
codesign --verify --strict "$B"
ditto -c -k --keepParent "$B" build/Shot-List-Maker-1.0.1.zip
echo "Ready in build/Shot-List-Maker-1.0.1.zip"
