#!/bin/bash
# Buduje "CloudSigner dla Acrobata.app" (arm64 + x86_64) i pakuje do ZIP.
set -euo pipefail
cd "$(dirname "$0")"
OUT="${BUILD_DIR:-$PWD/dist}"
APP="$OUT/CloudSigner dla Acrobata.app"
rm -rf "$OUT"; mkdir -p "$APP/Contents/MacOS"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13.0" Sources/Core.swift Sources/main.swift -o "$OUT/bin-$arch"
done
lipo -create "$OUT/bin-arm64" "$OUT/bin-x86_64" -output "$APP/Contents/MacOS/CloudSignerAcrobat"
rm "$OUT"/bin-*
cp Resources/Info.plist "$APP/Contents/Info.plist"
xattr -cr "$APP"
codesign --force --sign - --options runtime --entitlements Resources/App.entitlements "$APP"
codesign --verify --strict --verbose=2 "$APP"
(cd "$OUT" && ditto -c -k --norsrc --noextattr --keepParent "CloudSigner dla Acrobata.app" "CloudSigner-dla-Acrobata-1.0.0.zip")
echo "Gotowe: $APP"
