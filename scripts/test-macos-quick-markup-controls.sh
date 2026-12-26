#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
check_dir="${repo_root}/.build/macos/quick-markup-controls-checks"
mkdir -p "${check_dir}"
swiftc \
  "${repo_root}/apps/macos/HeySnap/Sources/Features/Annotations/AnnotationDefaults.swift" \
  "${repo_root}/apps/macos/HeySnap/Sources/Features/Capture/QuickMarkupPropertyBarLayout.swift" \
  "${repo_root}/apps/macos/HeySnap/Tests/QuickMarkupPropertyBarLayoutTests.swift" \
  -o "${check_dir}/check"
"${check_dir}/check"

sources=()
while IFS= read -r source; do sources+=("${source}"); done < <(find "${repo_root}/packages/HeySnapCore/Sources" -name '*.swift' -print)
ditto "${repo_root}/apps/macos/HeySnap/Resources/Icons" "${check_dir}/Icons"
swiftc "${sources[@]}" \
  "${repo_root}"/apps/macos/HeySnap/Sources/Features/Design/*.swift \
  "${repo_root}"/apps/macos/HeySnap/Sources/Features/Annotations/*.swift \
  "${repo_root}"/apps/macos/HeySnap/Sources/Features/Capture/*.swift \
  "${repo_root}/apps/macos/HeySnap/Tests/QuickMarkupDeletionTests.swift" \
  -o "${check_dir}/deletion"
"${check_dir}/deletion" "${check_dir}"
