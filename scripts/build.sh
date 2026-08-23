#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DERIVED_DATA="${PROJECT_ROOT}/build/DerivedData"
BUILT_APP="${DERIVED_DATA}/Build/Products/Debug/StayAwake.app"
OUTPUT_APP="${PROJECT_ROOT}/build/StayAwake.app"

xcodebuild \
  -project "${PROJECT_ROOT}/StayAwake.xcodeproj" \
  -scheme StayAwake \
  -configuration Debug \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO \
  clean build

if [[ ! -d "${BUILT_APP}" ]]; then
  echo "Expected app bundle was not produced at ${BUILT_APP}" >&2
  exit 1
fi

rm -rf "${OUTPUT_APP}"
/usr/bin/ditto "${BUILT_APP}" "${OUTPUT_APP}"
/usr/bin/codesign --force --deep --sign - "${OUTPUT_APP}"
/usr/bin/codesign --verify --deep --strict "${OUTPUT_APP}"

echo "Built ${OUTPUT_APP}"
