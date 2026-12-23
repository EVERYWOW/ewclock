#!/usr/bin/env bash
# Archives EW Clock (iOS/iPadOS + macOS) and uploads it to TestFlight (App Store Connect). Runs on the nomac Mac;
# bin/deploy calls it with the App Store Connect API key installed as on-request nomac secrets.
#
# Usage: scripts/testflight.sh                          archive + export, then upload iOS and macOS
#        scripts/testflight.sh --archive-only           archive + export the App Store Connect packages (no upload)
#        scripts/testflight.sh --upload-only [all|ios|macos]
#                                                       upload archives created earlier; the platform argument
#                                                       supports retrying one platform without duplicating an
#                                                       accepted upload
#
# Archives are not signed with local certificates. The export steps use the App Store Connect API key for
# cloud-managed distribution signing, so a release needs only the API key, not development or distribution
# identities in this Mac's keychain. The iOS app has no entitlements and is archived unsigned. The Mac app is
# signed ad hoc so its sandbox entitlement is kept.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT_DIR/EWClock.xcodeproj"
ARCHIVE_DIR="$ROOT_DIR/build/archives"
EXPORT_DIR="$ROOT_DIR/build/exports"
UPLOAD_DIR="$ROOT_DIR/build/uploads"
DERIVED_DATA="$ROOT_DIR/build/ArchiveDerivedData"
TEAM_ID="L69664DD39"

IOS_ARCHIVE="$ARCHIVE_DIR/EWClock-iOS.xcarchive"
MACOS_ARCHIVE="$ARCHIVE_DIR/EWClock-macOS.xcarchive"

usage() { sed -n '4,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

MODE=all PLATFORM=all
case "${1:-}" in
  "") ;;
  --archive-only) MODE=archive ;;
  --upload-only) MODE=upload; PLATFORM="${2:-all}"; [[ $# -le 2 ]] || { usage >&2; exit 2; } ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
if [[ "$MODE" == archive && $# -gt 1 ]] || [[ "$MODE" == all && $# -gt 0 ]]; then usage >&2; exit 2; fi
case "$PLATFORM" in all|ios|macos) ;; *) usage >&2; exit 2 ;; esac

# shellcheck source=scripts/asc_env.sh
source "$ROOT_DIR/scripts/asc_env.sh"

archive_and_export() {
  "$ROOT_DIR/scripts/generate.sh"
  rm -rf "$IOS_ARCHIVE" "$MACOS_ARCHIVE" "$EXPORT_DIR/iOS" "$EXPORT_DIR/macOS"
  mkdir -p "$ARCHIVE_DIR" "$EXPORT_DIR"

  xcodebuild \
    -project "$PROJECT" \
    -scheme EWClock-iOS \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$DERIVED_DATA" \
    -archivePath "$IOS_ARCHIVE" \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    CODE_SIGNING_ALLOWED=NO \
    archive

  xcodebuild \
    -project "$PROJECT" \
    -scheme EWClock-macOS \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    -derivedDataPath "$DERIVED_DATA" \
    -archivePath "$MACOS_ARCHIVE" \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY=- \
    PROVISIONING_PROFILE_SPECIFIER= \
    archive

  local expected_build expected_version ios_info macos_info ios_build macos_build ios_version macos_version ios_bundle macos_bundle
  expected_build="$(sed -nE 's/^ *CURRENT_PROJECT_VERSION: *"?([0-9]+)"? *$/\1/p' "$ROOT_DIR/project.yml" | head -1)"
  expected_version="$(sed -nE 's/^ *MARKETING_VERSION: *"?([0-9.]+)"? *$/\1/p' "$ROOT_DIR/project.yml" | head -1)"
  ios_info="$IOS_ARCHIVE/Products/Applications/EW Clock.app/Info.plist"
  macos_info="$MACOS_ARCHIVE/Products/Applications/EW Clock.app/Contents/Info.plist"
  [[ -f "$ios_info" && -f "$macos_info" ]] || { echo "Missing archived Info.plist (iOS: $ios_info, macOS: $macos_info)" >&2; exit 1; }

  ios_build="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$ios_info")"
  macos_build="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$macos_info")"
  ios_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ios_info")"
  macos_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$macos_info")"
  ios_bundle="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$ios_info")"
  macos_bundle="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$macos_info")"

  if [[ "$ios_build" != "$expected_build" || "$macos_build" != "$expected_build" || \
        "$ios_version" != "$expected_version" || "$macos_version" != "$expected_version" || \
        "$ios_bundle" != "ch.everywow.clock" || "$macos_bundle" != "ch.everywow.clock" ]]; then
    echo "Archive metadata mismatch: project.yml=${expected_version} (${expected_build}), iOS=${ios_bundle} ${ios_version} (${ios_build}), macOS=${macos_bundle} ${macos_version} (${macos_build})" >&2
    exit 1
  fi

  xcodebuild \
    -exportArchive \
    -archivePath "$IOS_ARCHIVE" \
    -exportPath "$EXPORT_DIR/iOS" \
    -exportOptionsPlist "$ROOT_DIR/ExportOptions-iOS.plist" \
    -allowProvisioningUpdates \
    "${ASC_AUTH_ARGS[@]}"

  xcodebuild \
    -exportArchive \
    -archivePath "$MACOS_ARCHIVE" \
    -exportPath "$EXPORT_DIR/macOS" \
    -exportOptionsPlist "$ROOT_DIR/ExportOptions-macOS.plist" \
    -allowProvisioningUpdates \
    "${ASC_AUTH_ARGS[@]}"

  echo "Created iOS archive: $IOS_ARCHIVE"
  echo "Created macOS archive: $MACOS_ARCHIVE"
  echo "Exported App Store Connect packages under: $EXPORT_DIR"
}

upload_archive() {
  local archive="$1"
  local output="$2"

  if [[ ! -d "$archive" ]]; then
    echo "Missing archive: $archive" >&2
    echo "Run ./scripts/testflight.sh --archive-only before uploading." >&2
    exit 1
  fi

  rm -rf "$output"
  xcodebuild \
    -exportArchive \
    -archivePath "$archive" \
    -exportPath "$output" \
    -exportOptionsPlist "$ROOT_DIR/ExportOptions-Upload.plist" \
    -allowProvisioningUpdates \
    "${ASC_AUTH_ARGS[@]}"
}

upload() {
  mkdir -p "$UPLOAD_DIR"
  case "$PLATFORM" in
    all)
      upload_archive "$IOS_ARCHIVE" "$UPLOAD_DIR/iOS"
      upload_archive "$MACOS_ARCHIVE" "$UPLOAD_DIR/macOS"
      ;;
    ios)
      upload_archive "$IOS_ARCHIVE" "$UPLOAD_DIR/iOS"
      ;;
    macos)
      upload_archive "$MACOS_ARCHIVE" "$UPLOAD_DIR/macOS"
      ;;
  esac
  echo "Uploaded $PLATFORM archive selection to App Store Connect."
}

if [[ "$MODE" != upload ]]; then archive_and_export; fi
if [[ "$MODE" != archive ]]; then upload; fi
