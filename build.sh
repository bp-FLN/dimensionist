#!/bin/sh
set -eu
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
destination=${1:-"$source_dir/build"}
contents="$destination/Dimensionist.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
xcrun swiftc -O -parse-as-library -target arm64-apple-macos14.0 \
    "$source_dir/DisplayCatalog.swift" "$source_dir/ResolutionPreview.swift" "$source_dir/DisplayProfile.swift" "$source_dir/Dimensionist.swift" \
    -o "$contents/MacOS/Dimensionist"
cp "$source_dir/AppIcon.icns" "$contents/Resources/AppIcon.icns"
cp "$source_dir/Info.plist" "$contents/Info.plist"
codesign --force --sign - "$destination/Dimensionist.app"
printf 'Built %s/Dimensionist.app\n' "$destination"
