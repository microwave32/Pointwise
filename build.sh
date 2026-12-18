#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
name="Pointwise"
id="local.pointwise.assistant"
if [[ "${1:-}" == "--preview" ]]; then
    name="Pointwise Preview"
    id="local.pointwise.preview"
fi
app="${POINTWISE_OUTPUT:-.}/$name.app"
bundle="$app/Contents"
flags=()
if [[ "${1:-}" == "--package" ]]; then
    flags=(-O -D DISTRIBUTION)
    id="${POINTWISE_BUNDLE_ID:-local.pointwise.dmgtest}"
fi
mkdir -p "$bundle/MacOS"
cat > "$bundle/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleExecutable</key><string>Pointwise</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>14</string>
<key>CFBundleShortVersionString</key><string>1.4</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
if [[ "${1:-}" == "--package" ]]; then
    mkdir -p "$bundle/Resources"
    cp "$POINTWISE_ICON" "$bundle/Resources/Pointwise.icns"
    plutil -insert CFBundleIconFile -string Pointwise "$bundle/Info.plist"
fi
tmp=$(mktemp -d "${TMPDIR:-/tmp}/PointwiseBuild.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
architectures=("$(uname -m)")
if [[ "${1:-}" == "--package" ]]; then architectures=(arm64 x86_64); fi
for arch in "${architectures[@]}"; do
    echo "Building Pointwise for $arch"
    swiftc "${flags[@]}" -target "$arch-apple-macosx14.0" -module-cache-path "${TMPDIR:-/tmp}/pointwise-cache-$arch" main.swift Typing.swift Dashboard.swift Connection.swift -o "$tmp/Pointwise-$arch"
done
if [[ "${1:-}" == "--package" ]]; then
    xcrun lipo -create "$tmp/Pointwise-arm64" "$tmp/Pointwise-x86_64" -output "$bundle/MacOS/Pointwise"
    xcrun lipo "$bundle/MacOS/Pointwise" -verify_arch arm64 x86_64
else
    mv "$tmp/Pointwise-${architectures[0]}" "$bundle/MacOS/Pointwise"
fi
codesign --force --options runtime --sign - "$app"
if [[ "${1:-}" != "--package" ]]; then "$bundle/MacOS/Pointwise" --test; fi
