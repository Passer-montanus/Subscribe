#!/bin/zsh
# Run from a clean checkout with Xcode. All output is local to .build.
set -euo pipefail
cd -- "${0:A:h:h}"
root="$PWD"
umask 022
mkdir -p .build
work="$(mktemp -d "$PWD/.build/package.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
release="$PWD/.build/release"
stem=Subscribe-macOS-universal
mkdir -p "$release" "$work/image"
app="$work/image/Subscribe.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

# Generate the icon afresh, using only the source file.
(cd "$work" && swift "$root/Tools/Icon.swift")
install -m 644 "$work/.build/Icon.icns" "$app/Contents/Resources/Subscribe.icns"
install -m 644 Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
for cpu in arm64 x86_64; do
  xcrun swiftc -swift-version 5 -O -module-name Subscribe \
    -target "$cpu-apple-macos14.0" Sources/*.swift -o "$work/$cpu"
done
binary="$app/Contents/MacOS/Subscribe"
xcrun lipo -create "$work/arm64" "$work/x86_64" -output "$binary"
chmod 755 "$binary"
xcrun lipo "$binary" -verify_arch arm64
xcrun lipo "$binary" -verify_arch x86_64
codesign --force --sign - --options runtime --timestamp=none "$app"
codesign --verify --all-architectures --strict --deep --verbose=2 "$app"

ditto -c -k --norsrc --keepParent "$app" "$work/$stem.zip"
unzip -tq "$work/$stem.zip"
ln -s /Applications "$work/image/Applications"
hdiutil create -quiet -volname Subscribe -fs HFS+ -format UDZO \
  -srcfolder "$work/image" "$work/$stem.dmg"
hdiutil verify -quiet "$work/$stem.dmg"
mv "$work/$stem.dmg" "$work/$stem.zip" "$release/"
cd "$release"
shasum -a 256 "$stem.dmg" "$stem.zip" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
printf 'Packages in %s\n' "$release"
