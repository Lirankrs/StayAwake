#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${PROJECT_ROOT}/StayAwake/Resources/Info.plist")"
DERIVED_DATA="${PROJECT_ROOT}/build/ReleaseDerivedData"
BUILT_APP="${DERIVED_DATA}/Build/Products/Release/StayAwake.app"
RELEASE_DIR="${PROJECT_ROOT}/build/release"
RELEASE_APP="${RELEASE_DIR}/StayAwake.app"
DMG_PATH="${RELEASE_DIR}/StayAwake-${VERSION}.dmg"
ZIP_PATH="${RELEASE_DIR}/StayAwake-${VERSION}.zip"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/stayawake-release.XXXXXX")"

cleanup() {
  rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

xcodebuild \
  -project "${PROJECT_ROOT}/StayAwake.xcodeproj" \
  -scheme StayAwake \
  -configuration Release \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO \
  clean build

if [[ ! -d "${BUILT_APP}" ]]; then
  echo "Expected app bundle was not produced at ${BUILT_APP}" >&2
  exit 1
fi

mkdir -p "${RELEASE_DIR}" "${STAGING_DIR}/dmg"
rm -rf "${RELEASE_APP}"
/usr/bin/ditto "${BUILT_APP}" "${RELEASE_APP}"

if [[ -n "${DEVELOPER_ID_APPLICATION:-}" ]]; then
  /usr/bin/codesign \
    --force \
    --deep \
    --options runtime \
    --timestamp \
    --sign "${DEVELOPER_ID_APPLICATION}" \
    "${RELEASE_APP}"
  echo "Signed with ${DEVELOPER_ID_APPLICATION}"
else
  /usr/bin/codesign --force --deep --sign - "${RELEASE_APP}"
  echo "Created a local ad-hoc signature (Developer ID not configured)."
fi

/usr/bin/codesign --verify --deep --strict --verbose=2 "${RELEASE_APP}"
/usr/bin/ditto "${RELEASE_APP}" "${STAGING_DIR}/dmg/StayAwake.app"
ln -s /Applications "${STAGING_DIR}/dmg/Applications"

rm -f "${DMG_PATH}"
if ! /usr/bin/hdiutil create \
    -volname "StayAwake ${VERSION}" \
    -srcfolder "${STAGING_DIR}/dmg" \
    -ov \
    -format UDZO \
    "${DMG_PATH}"; then
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    echo "DMG creation failed; notarization cannot continue." >&2
    exit 1
  fi

  rm -f "${ZIP_PATH}"
  /usr/bin/ditto -c -k --sequesterRsrc --keepParent "${RELEASE_APP}" "${ZIP_PATH}"
  echo "DMG creation is unavailable in this environment. Created ${ZIP_PATH} instead."
  exit 0
fi

if [[ -n "${DEVELOPER_ID_APPLICATION:-}" ]]; then
  /usr/bin/codesign \
    --force \
    --timestamp \
    --sign "${DEVELOPER_ID_APPLICATION}" \
    "${DMG_PATH}"
fi

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  if [[ -z "${DEVELOPER_ID_APPLICATION:-}" ]]; then
    echo "NOTARY_PROFILE requires DEVELOPER_ID_APPLICATION." >&2
    exit 1
  fi

  xcrun notarytool submit \
    "${DMG_PATH}" \
    --keychain-profile "${NOTARY_PROFILE}" \
    --wait
  xcrun stapler staple "${DMG_PATH}"
  xcrun stapler validate "${DMG_PATH}"
  echo "Notarization complete."
else
  echo "Notarization skipped (NOTARY_PROFILE not configured)."
fi

echo "Created ${DMG_PATH}"
