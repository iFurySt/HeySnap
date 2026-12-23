#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/macos
swiftc apps/macos/HeySnap/Sources/Features/{Annotations/AnnotationCursors,Capture/PinnedScreenshotWindowController}.swift \
  apps/macos/HeySnap/Tests/PinTests.swift -o .build/macos/check-pin
.build/macos/check-pin
