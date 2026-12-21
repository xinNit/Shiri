#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
mkdir -p .build
work=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
mkdir "$work/source" "$work/image"
cp ./*.swift Info.plist build.sh "$work/source/"
cp -R Tools "$work/source/"
(
  cd "$work/source"
  bash build.sh --universal
  swiftc Model.swift Tools/Tests.swift -o .build/tests
  .build/tests
  archs=$(lipo -archs .build/拾日.app/Contents/MacOS/Shiri)
  [[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]] || exit 1
  ditto --norsrc --noextattr .build/拾日.app "$work/image/拾日.app"
)
codesign --verify --strict "$work/image/拾日.app"
ln -s /Applications "$work/image/Applications"
name="Shiri-$version-macOS-universal.dmg"
hdiutil create -ov -volname "拾日 $version" -fs HFS+ -srcfolder "$work/image" -format UDZO "$work/$name"
hdiutil verify "$work/$name"
mkdir -p .build/release
mv "$work/$name" .build/release/
(cd .build/release && shasum -a 256 "$name")
