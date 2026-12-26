#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/macos/pin-checks
ditto apps/macos/HeySnap/Resources/Icons .build/macos/pin-checks/Icons
swiftc apps/macos/HeySnap/Sources/Features/Design/*.swift apps/macos/HeySnap/Sources/Features/{Annotations/AnnotationCursors,Capture/PinnedScreenshotWindowController}.swift \
  apps/macos/HeySnap/Tests/PinTests.swift -o .build/macos/pin-checks/check-pin
.build/macos/pin-checks/check-pin
