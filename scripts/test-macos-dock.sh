#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" != "--interactive" ]]; then
  echo "This test opens windows and takes keyboard focus. Use --interactive on an idle test desktop." >&2
  exit 2
fi
cd "$(dirname "$0")/.."

# Use a separate bundle so Launch Services reopens the test process, not the installed app.
contents="$PWD/.build/macos/dock-checks/HeySnapDockTests.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp apps/macos/HeySnap/Resources/Info.plist "$contents/Info.plist"
plutil -replace CFBundleIdentifier -string com.ifuryst.HeySnap.DockTests "$contents/Info.plist"
plutil -replace CFBundleExecutable -string HeySnapDockTests "$contents/Info.plist"
ditto apps/macos/HeySnap/Resources/Icons "$contents/Resources/Icons"
sparkle="$(./scripts/prepare-sparkle.sh)"
sources=()
while IFS= read -r source; do sources+=("$source"); done < <(find apps/macos/HeySnap/Sources packages/HeySnapCore/Sources -name '*.swift')
swiftc -whole-module-optimization -D HEYSNAP_DOCK_TEST -parse-as-library -F "$sparkle" -Xlinker -rpath -Xlinker "$sparkle" \
  "${sources[@]}" apps/macos/HeySnap/Tests/DockTests.swift -o "$contents/MacOS/HeySnapDockTests"
"$contents/MacOS/HeySnapDockTests" -ApplePersistenceIgnoreState YES
