#!/usr/bin/env bash
# Package the Mach-O executable and its compiled library into a local app.
set -euo pipefail
build=$(cd "$1" && pwd)
app=${2:-"$build/Halo 3.app"}
for input in halo3 halo3.metallib; do
  [[ -s "$build/$input" ]] || { echo "Missing $build/$input" >&2; exit 1; }
done
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m755 "$build/halo3" "$app/Contents/MacOS/halo3"
install -m644 "$build/halo3.metallib" "$app/Contents/Resources/halo3.metallib"
install -m644 "$(dirname "$0")/Info.plist" "$app/Contents/Info.plist"
if [[ $(uname -s) == Darwin ]]; then
  codesign --force --sign - "$app"
  codesign --verify --strict "$app"
fi
echo "$app"
