#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DERIVED_DATA="${PROJECT_ROOT}/build/DerivedData"
TEST_BUNDLE="${DERIVED_DATA}/Build/Products/Debug/StayAwakeTests.xctest"

xcodebuild \
  -project "${PROJECT_ROOT}/StayAwake.xcodeproj" \
  -scheme StayAwake \
  -configuration Debug \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO \
  build-for-testing

if [[ ! -d "${TEST_BUNDLE}" ]]; then
  echo "Expected test bundle was not produced at ${TEST_BUNDLE}" >&2
  exit 1
fi

xcrun xctest "${TEST_BUNDLE}"
