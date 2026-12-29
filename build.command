#!/bin/zsh
set -euo pipefail
cd -- "${0:A:h}"
umask 077
mkdir -p .build
if [[ ! -f .build/Icon.icns || Tools/Icon.swift -nt .build/Icon.icns ]]; then
    swift Tools/Icon.swift
fi
app=.build/Subscribe.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -swift-version 5 -O -target $(uname -m)-apple-macos14.0 -module-name Subscribe Sources/*.swift -o "$app/Contents/MacOS/Subscribe"
cp Info.plist "$app/Contents/Info.plist"
cp .build/Icon.icns "$app/Contents/Resources/Subscribe.icns"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --options runtime --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
printf '%s\n' "$PWD/$app"
