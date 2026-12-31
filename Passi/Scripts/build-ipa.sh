#!/bin/bash
# Builds the SideInstaller IPA. SideInstaller with a free Apple ID cannot sign HealthKit or App Groups,
# so those entitlements are removed here. In that build Stride counts steps with the motion sensor,
# and the widget shows the last count saved while the app group was available, or zero.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${ROOT}/build"
ARCHIVE="${BUILD_DIR}/Passi.xcarchive"
PAYLOAD="${BUILD_DIR}/Payload"
DIST="${ROOT}/dist"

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

# SideInstaller re-signs the IPA. Keep the bundle unsigned.
rm -f "${PAYLOAD}/Passi.app/embedded.mobileprovision"
find "${PAYLOAD}/Passi.app" -name embedded.mobileprovision -delete
if codesign -d --entitlements :- "${PAYLOAD}/Passi.app" 2>/dev/null | grep -Eq "com.apple.developer.healthkit|application-groups"; then
  echo "The SideInstaller build must not carry HealthKit or App Group entitlements" >&2
  exit 1
fi

DISPLAY_NAME="$(plutil -extract CFBundleDisplayName raw "${PAYLOAD}/Passi.app/Info.plist")"
VERSION="$(plutil -extract CFBundleShortVersionString raw "${PAYLOAD}/Passi.app/Info.plist")"
BUILD="$(plutil -extract CFBundleVersion raw "${PAYLOAD}/Passi.app/Info.plist")"
if [[ -z "${DISPLAY_NAME}" || -z "${VERSION}" || -z "${BUILD}" ]]; then
  echo "The built app is missing its display name, version, or build" >&2
  exit 1
fi
IPA="${DIST}/${DISPLAY_NAME}-${VERSION}-${BUILD}.ipa"

(
  cd "${BUILD_DIR}"
  zip -qry "${IPA}" Payload
)

echo "Wrote ${IPA}"
unzip -l "${IPA}" | sed -n '1,12p'
file "${PAYLOAD}/Passi.app/Passi"
plutil -extract CFBundleIdentifier raw "${PAYLOAD}/Passi.app/Info.plist"
plutil -extract CFBundleDisplayName raw "${PAYLOAD}/Passi.app/Info.plist"
plutil -extract CFBundleShortVersionString raw "${PAYLOAD}/Passi.app/Info.plist"
plutil -extract MinimumOSVersion raw "${PAYLOAD}/Passi.app/Info.plist"
ls "${PAYLOAD}/Passi.app/PlugIns" 2>/dev/null || echo "note: no widget embedded"
echo "localizations: $(find "${PAYLOAD}/Passi.app" -maxdepth 1 -name '*.lproj' | wc -l | tr -d ' ')"
