#!/usr/bin/env bash
set -u
cd "$(dirname "$0")"
failed=0

generate() {
  haxe -cp . -cp ../source -main Main -D "$1" $2 -D HXCPP_ARM64 -D no-compilation --library hxcpp --macro "include('extension.macro.apple')" --cpp "out/$1" || exit 1
}

compile() {
  local sdk="$1" target="$2" folder="$3" root
  root=$(xcrun --sdk "$sdk" --show-sdk-path)
  for file in "$folder"/extension-macro/*.mm ../project/src/ExtensionMacro.mm; do
    if ! xcrun --sdk "$sdk" clang++ -fsyntax-only -x objective-c++ -std=c++17 -fobjc-arc -target "$target" -isysroot "$root" -I../project/include -Wall -Wunguarded-availability -Wno-unused-function -Wno-deprecated-declarations "$file"; then
      failed=$((failed + 1))
    fi
  done
}

haxe -cp . -cp ../source -main Main --macro "include('extension.macro.apple')" --interp || exit 1
generate mac "-D macos"
generate ios "-D iphone"
if command -v xcrun > /dev/null; then
  compile macosx arm64-apple-macos11.0 out/mac
  compile iphoneos arm64-apple-ios16.0 out/ios
fi
echo "$failed files with errors"
exit "$failed"
