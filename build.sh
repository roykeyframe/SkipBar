#!/bin/zsh
set -eu
cd "$(dirname "$0")"
bundle="${1:-SkipBar.app}"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" work/cache work/Icons.iconset
cp Info.plist "$bundle/Contents/Info.plist"
flags=(-O -swift-version 5 -module-cache-path "$PWD/work/cache" -framework Cocoa)
xcrun swiftc "${flags[@]}" -parse-as-library -D MAKE_ICONS SkipIcon.swift -o work/DrawIcon
work/DrawIcon
iconutil -c icns -o "$bundle/Contents/Resources/SkipBar.icns" work/Icons.iconset
cp SkipBar.swift work/main.swift
minimum=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
for arch in arm64 x86_64; do
    xcrun swiftc "${flags[@]}" -target "$arch-apple-macosx$minimum" -framework ApplicationServices work/main.swift SkipIcon.swift -o "work/SkipBar-$arch"
done
binary="$bundle/Contents/MacOS/SkipBar"
xcrun lipo -create work/SkipBar-arm64 work/SkipBar-x86_64 -output "$binary"
for arch in arm64 x86_64; do
    actual=$(xcrun vtool -arch "$arch" -show-build "$binary" | awk '/minos/ {print $2}')
    [[ "$actual" == "$minimum" ]] || { echo "Unexpected deployment target: $arch $actual" >&2; exit 1; }
    echo "$arch macOS $actual"
done
codesign --force --sign - --identifier local.roy.SkipBar "$bundle"
codesign --verify --all-architectures --strict "$bundle"
plutil -lint "$bundle/Contents/Info.plist"
