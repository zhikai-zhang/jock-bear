#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p build
tmp=$(mktemp -d "${TMPDIR:-/tmp}/jock-bear.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Jock Bear.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources/FolderIcons/"{Blue,Mix}
cp Resources/*.png Resources/*.bin Resources/*.icns "$app/Contents/Resources/"
for group in Blue Mix; do
  cp Resources/FolderIcons/"$group"/*.png "$app/Contents/Resources/FolderIcons/$group/"
done
xcrun swiftc -parse-as-library -whole-module-optimization -O -c Sources/Dance.swift Sources/Folders.swift -o "$tmp/Animations.o"
xcrun clang -fobjc-arc -O2 -c Sources/main.m -o "$tmp/main.o"
xcrun swiftc "$tmp/main.o" "$tmp/Animations.o" -framework Cocoa -framework ServiceManagement -framework UniformTypeIdentifiers -o "$app/Contents/MacOS/JockBear"
xattr -cr "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ -e 'build/Jock Bear.app' ]]; then mv 'build/Jock Bear.app' "$tmp/previous.app"; fi
mv "$app" build/
echo "Built build/Jock Bear.app"
