#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:---local}"
case "$mode" in
  --local) export POINTWISE_BUNDLE_ID=local.pointwise.dmgtest; suffix=LOCAL-TEST ;;
  --community) export POINTWISE_BUNDLE_ID=local.pointwise.community; suffix=Community ;;
  --release)
    : "${POINTWISE_BUNDLE_ID:?Set a permanent bundle ID you control}"
    : "${DEVELOPER_ID:?Set the Developer ID Application certificate name}"
    : "${NOTARY_PROFILE:=Pointwise}"
    [[ "$DEVELOPER_ID" == "Developer ID Application: "* ]] || exit 2
    security find-identity -v -p codesigning | grep -F "\"$DEVELOPER_ID\"" >/dev/null || { echo 'Missing Developer ID Application identity' >&2; exit 1; }
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null
    suffix=macOS
    ;;
  *) echo "Usage: ./package.sh --local | --community | --release" >&2; exit 2 ;;
esac
mkdir -p dist
work=$(mktemp -d "${TMPDIR:-/tmp}/Pointwise.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/Pointwise.iconset" "$work/test" "$work/image"
export POINTWISE_ICON="$work/Pointwise.icns"
swift -module-cache-path /private/tmp/pointwise-cache packaging/Icon.swift "$work/Pointwise.iconset"
iconutil -c icns "$work/Pointwise.iconset" -o "$POINTWISE_ICON"
POINTWISE_OUTPUT="$work/test" ./build.sh
POINTWISE_OUTPUT="$work/image" ./build.sh --package
app="$work/image/Pointwise.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
file="Pointwise-$version-$suffix-Universal.dmg"
image="$work/$file"
if [[ "$mode" == --release ]]; then
    codesign --force --timestamp --options runtime --sign "$DEVELOPER_ID" "$app"
fi
codesign --verify --all-architectures --strict --verbose=2 "$app"
ln -s /Applications "$work/image/Applications"
if [[ "$mode" == --local ]]; then
    printf '%s\n' 'Local test only. This build is ad hoc signed and has not been notarized by Apple. Do not distribute.' > "$work/image/LOCAL TEST ONLY.txt"
fi
if [[ "$mode" == --community ]]; then
    cp packaging/Community.txt "$work/image/Read Me.txt"
fi
hdiutil create -fs HFS+ -volname Pointwise -srcfolder "$work/image" -format UDZO "$image"
if [[ "$mode" == --release ]]; then
    codesign --timestamp --sign "$DEVELOPER_ID" "$image"
    xcrun notarytool submit "$image" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json > "$work/result.json"
    cat "$work/result.json"
    if [[ $(plutil -extract status raw "$work/result.json") != Accepted ]]; then
        xcrun notarytool log "$(plutil -extract id raw "$work/result.json")" --keychain-profile "$NOTARY_PROFILE"
        exit 1
    fi
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
    codesign --verify --all-architectures --strict "$image"
    spctl --assess --type open --context context:primary-signature --verbose=4 "$image"
fi
hdiutil verify "$image"
mv "$image" "dist/$file"
(cd dist && shasum -a 256 "$file" > "$file.sha256" && shasum -a 256 -c "$file.sha256")
