#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${ROOT}/build"
ARCHIVE="${BUILD_DIR}/Passi.xcarchive"
PAYLOAD="${BUILD_DIR}/Payload"
DIST="${ROOT}/dist"
IPA="${DIST}/Passi.ipa"

rm -rf "${BUILD_DIR}" "${DIST}"
mkdir -p "${BUILD_DIR}" "${DIST}"

xcodebuild archive \
  -project "${ROOT}/Passi.xcodeproj" \
  -scheme Passi \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "${ARCHIVE}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  ONLY_ACTIVE_ARCH=NO

APP="${ARCHIVE}/Products/Applications/Passi.app"
if [[ ! -d "${APP}" ]]; then
  echo "Passi.app was not produced" >&2
  exit 1
fi

mkdir -p "${PAYLOAD}"
cp -R "${APP}" "${PAYLOAD}/Passi.app"

# SideStore re-signs the IPA. Keep the bundle unsigned and free of restricted entitlements.
rm -f "${PAYLOAD}/Passi.app/embedded.mobileprovision"
if codesign -d --entitlements :- "${PAYLOAD}/Passi.app" 2>/dev/null | grep -q "com.apple.developer.healthkit"; then
  echo "HealthKit entitlement must not be present in the SideStore build" >&2
  exit 1
fi

(
  cd "${BUILD_DIR}"
  zip -qry "${IPA}" Payload
)

echo "Wrote ${IPA}"
unzip -l "${IPA}" | head
file "${PAYLOAD}/Passi.app/Passi"
plutil -extract CFBundleIdentifier raw "${PAYLOAD}/Passi.app/Info.plist"
plutil -extract MinimumOSVersion raw "${PAYLOAD}/Passi.app/Info.plist"
