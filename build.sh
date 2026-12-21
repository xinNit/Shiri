#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=".build/拾日.app"
mkdir -p "$app/Contents/"{MacOS,Resources} .build/art.iconset
if [[ ! -e .build/art.icns || Tools/Icon.swift -nt .build/art.icns ]]; then
  swift Tools/Icon.swift
  for size in 16 32 128 256 512; do
    sips -z $size $size .build/art.png --out ".build/art.iconset/icon_${size}x${size}.png" >/dev/null
    sips -z $((size*2)) $((size*2)) .build/art.png --out ".build/art.iconset/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns .build/art.iconset
fi
cp .build/art.icns "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/Info.plist"
if [[ "${1:-}" == "--universal" ]]; then
  for arch in arm64 x86_64; do
    swiftc -O -parse-as-library -target "$arch-apple-macosx14.0" ./*.swift -o ".build/Shiri-$arch"
  done
  lipo -create .build/Shiri-arm64 .build/Shiri-x86_64 -output "$app/Contents/MacOS/Shiri"
else
  swiftc -parse-as-library -target "$(uname -m)-apple-macosx14.0" ./*.swift -o "$app/Contents/MacOS/Shiri"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
