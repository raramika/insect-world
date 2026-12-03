#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT_DIR/ios/InsectWorld.xcodeproj"
ARCHIVE_PATH="${1:-}"

settings="$(xcodebuild -project "$PROJECT" -scheme InsectWorld -configuration Release -showBuildSettings 2>/dev/null)"
grep -q 'CODE_SIGN_STYLE = Automatic' <<<"$settings" || { echo "Release signing style is not Automatic" >&2; exit 1; }
grep -q 'DEVELOPMENT_TEAM = ' <<<"$settings" || { echo "Release development team is missing" >&2; exit 1; }
grep -q 'PRODUCT_BUNDLE_IDENTIFIER = com.xinghebit.insectworld' <<<"$settings" || { echo "Unexpected bundle identifier" >&2; exit 1; }

asset_dir="$ROOT_DIR/ios/InsectWorld/Resources/MetalAssets"
[[ "$(find "$asset_dir" -maxdepth 1 -name '*.iwm' | wc -l | tr -d ' ')" == "93" ]] || { echo "Expected 93 source Metal assets" >&2; exit 1; }
[[ "$(find "$asset_dir" -maxdepth 1 -name 'catalog.*.json' | wc -l | tr -d ' ')" == "7" ]] || { echo "Expected 7 source catalog files" >&2; exit 1; }
node "$ROOT_DIR/scripts/check-catalog-localization.mjs" "$asset_dir"

# The Build 3 review train intentionally offers only the non-consumable catalog
# unlock. Prevent old subscription marketing/review material from accidentally
# returning in a later archive while the release flag remains off.
release_features="$ROOT_DIR/ios/InsectWorld/PremiumEntitlements.swift"
metadata="$ROOT_DIR/ios/AppStore/metadata.md"
if grep -q 'static let aiSubscriptionsEnabled = false' "$release_features"; then
  ! grep -q 'AI Pro' "$metadata" || { echo "App Store metadata advertises AI Pro while it is disabled in this release" >&2; exit 1; }
  ! grep -q 'DeepSeek V4 Flash' "$metadata" || { echo "App Store metadata advertises online AI while it is disabled in this release" >&2; exit 1; }
  if find "$ROOT_DIR/ios/AppStore/Review" "$ROOT_DIR/ios/AppStore/Screenshots" -type f \( -iname '*ai-pro*' -o -iname '*subscription*' \) -print -quit | grep -q .; then
    echo "Disabled AI Pro release still contains AI Pro review material" >&2
    exit 1
  fi
else
  # AI Pro is on: the store copy, privacy manifest and StoreKit config must say so too.
  grep -q 'auto-renew' "$metadata" || { echo "AI Pro is enabled but metadata lacks auto-renewal terms" >&2; exit 1; }
  manifest="$ROOT_DIR/ios/InsectWorld/Resources/PrivacyInfo.xcprivacy"
  for type in NSPrivacyCollectedDataTypeOtherUserContent NSPrivacyCollectedDataTypePurchaseHistory; do
    grep -q "$type" "$manifest" || { echo "AI Pro is enabled but PrivacyInfo.xcprivacy does not declare $type" >&2; exit 1; }
  done
  for product in com.xinghebit.insectworld.ai.monthly com.xinghebit.insectworld.ai.yearly; do
    grep -q "$product" "$ROOT_DIR/ios/InsectWorld/InsectWorld.storekit" || { echo "StoreKit config is missing $product" >&2; exit 1; }
  done
fi

if [[ -n "$ARCHIVE_PATH" ]]; then
  app="$ARCHIVE_PATH/Products/Applications/InsectWorld.app"
  [[ -d "$app" ]] || { echo "Archive app not found: $app" >&2; exit 1; }
  [[ "$(find "$app" -maxdepth 1 -name '*.iwm' | wc -l | tr -d ' ')" == "93" ]] || { echo "Archive is missing Metal assets" >&2; exit 1; }
  [[ "$(find "$app" -maxdepth 1 -name 'catalog.*.json' | wc -l | tr -d ' ')" == "7" ]] || { echo "Archive is missing localized catalogs" >&2; exit 1; }
  node "$ROOT_DIR/scripts/check-catalog-localization.mjs" "$app"
  codesign_info="$(codesign -dvv "$app" 2>&1 || true)"
  grep -q 'Authority=' <<<"$codesign_info" || { echo "Archive is unsigned; Distribution signing is still required" >&2; exit 1; }
  grep -R -a -E 'deepseek\.key|sk-[A-Za-z0-9]{20,}|api[_-]?key' "$app" >/dev/null && {
    echo "Potential provider credential found in app bundle" >&2
    exit 1
  } || true
fi

echo "iOS Release preflight passed${ARCHIVE_PATH:+ for $ARCHIVE_PATH}"
