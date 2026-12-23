#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT_DIR/EWClock.xcodeproj"
DERIVED_DATA="$ROOT_DIR/build/DerivedData"

# shellcheck source=scripts/local_signing.sh
source "$ROOT_DIR/scripts/local_signing.sh"

"$ROOT_DIR/scripts/generate.sh"

plutil -lint \
  "$ROOT_DIR/ExportOptions-iOS.plist" \
  "$ROOT_DIR/ExportOptions-macOS.plist" \
  "$ROOT_DIR/ExportOptions-Upload.plist" \
  "$ROOT_DIR/EWClock/macOS/EWClockMac.entitlements" \
  "$ROOT_DIR/build/generated/EWClock-iOS-Info.plist" \
  "$ROOT_DIR/build/generated/EWClock-macOS-Info.plist" \
  "$ROOT_DIR/build/generated/EWClockTests-Info.plist" >/dev/null

for plist in \
  "$ROOT_DIR/build/generated/EWClock-iOS-Info.plist" \
  "$ROOT_DIR/build/generated/EWClock-macOS-Info.plist"; do
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")" == '$(CURRENT_PROJECT_VERSION)' ]] \
    || { echo "ERROR: $plist CFBundleVersion must be bound to \$(CURRENT_PROJECT_VERSION)" >&2; exit 1; }
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")" == '$(MARKETING_VERSION)' ]] \
    || { echo "ERROR: $plist CFBundleShortVersionString must be bound to \$(MARKETING_VERSION)" >&2; exit 1; }
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :ITSAppUsesNonExemptEncryption' "$plist")" == 'false' ]] \
    || { echo "ERROR: $plist ITSAppUsesNonExemptEncryption must be false" >&2; exit 1; }
done

xcodebuild \
  -project "$PROJECT" \
  -scheme EWClockTests \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  "${LOCAL_SIGNING_ARGS[@]}" \
  test

xcodebuild \
  -project "$PROJECT" \
  -scheme EWClock-iOS \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$DERIVED_DATA" \
  "${LOCAL_SIGNING_ARGS[@]}" \
  build

xcodebuild \
  -project "$PROJECT" \
  -scheme EWClock-macOS \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  "${LOCAL_SIGNING_ARGS[@]}" \
  build
