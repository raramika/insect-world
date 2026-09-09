#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
STAMP="${RELEASE_STAMP:-$(date +%Y%m%d-%H%M%S)}"
ARCHIVE_PATH="${ARCHIVE_PATH:-/tmp/InsectWorld-${STAMP}.xcarchive}"
EXPORT_PATH="${EXPORT_PATH:-/tmp/InsectWorld-${STAMP}-export}"

npm --prefix "$ROOT_DIR" run build:metal-assets
(
  cd "$ROOT_DIR/ios"
  xcodegen generate
  xcodebuild \
    -project InsectWorld.xcodeproj \
    -scheme InsectWorld \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath "$ARCHIVE_PATH" \
    -allowProvisioningUpdates \
    archive
)

npm --prefix "$ROOT_DIR" run ios:release-preflight -- "$ARCHIVE_PATH"

if [[ "$EXPORT_PATH" != /tmp/InsectWorld-*-export ]]; then
  echo "Refusing to clear an unexpected export path: $EXPORT_PATH" >&2
  exit 1
fi
rm -rf "$EXPORT_PATH"
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportOptionsPlist "$ROOT_DIR/ios/AppStore/ExportOptions.plist" \
  -exportPath "$EXPORT_PATH" \
  -allowProvisioningUpdates

echo "Exported signed iOS package to $EXPORT_PATH"
