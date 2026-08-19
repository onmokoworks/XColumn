#!/bin/sh
set -eu

cd "$(dirname "$0")"
swift build -c release

app_dir=".build/XColumn Mac.app"
contents="$app_dir/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp .build/release/XColumnMac "$contents/MacOS/XColumnMac"
cp Info.plist "$contents/Info.plist"
codesign --force --sign - "$app_dir"

printf '%s\n' "$PWD/$app_dir"
