#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:${PATH}"
PROJECT_DIR="/Users/copperchadwick/Documents/AppDev/PointCloudScanner"
OUT_ROOT="${PROJECT_DIR}/docs/help/assets"
BUNDLE_ID="com.appdev.PointCloudScanner"
DERIVED_DATA="/tmp/pcs_doc_capture_dd"

mkdir -p "${OUT_ROOT}/ipad-pro-11-m5" "${OUT_ROOT}/iphone-18-pro" "${OUT_ROOT}/ipad-mini-a20-pro"

cd "${PROJECT_DIR}"

echo "=== Building PointCloudScanner for iOS Simulator ==="
xcodebuild build \
  -project PointCloudScanner.xcodeproj \
  -scheme PointCloudScanner \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "${DERIVED_DATA}" \
  -quiet

APP_PATH="${DERIVED_DATA}/Build/Products/Debug-iphonesimulator/PointCloudScanner.app"

capture_device() {
  local UDID="$1"
  local SLUG="$2"
  shift 2
  local ROUTES=("$@")

  echo "=== Booting ${SLUG} (${UDID}) ==="
  xcrun simctl shutdown all >/dev/null 2>&1 || true
  xcrun simctl boot "${UDID}" >/dev/null 2>&1 || true
  xcrun simctl bootstatus "${UDID}" -b >/dev/null
  xcrun simctl install "${UDID}" "${APP_PATH}"

  for route in "${ROUTES[@]}"; do
    xcrun simctl terminate "${UDID}" "${BUNDLE_ID}" >/dev/null 2>&1 || true
    xcrun simctl launch "${UDID}" "${BUNDLE_ID}" -docRoute "${route}" >/dev/null
    sleep 4.5
    xcrun simctl io "${UDID}" screenshot --type=png "${OUT_ROOT}/${SLUG}/${route}.png" >/dev/null
    echo "  Captured ${SLUG}/${route}.png"
  done
}

# 1. iPad Pro 11-inch (M5) — Full workflow + supporting sheets
capture_device "3746F8BE-BE2F-49B9-BEA8-FA8D3012C788" "ipad-pro-11-m5" \
  library capture hygiene datum model model_create model_auto verify_preview verify_measure verify_qa deliver sheet_crs sheet_templates sheet_upload

# 2. iPhone 18 Pro — Compact width field capture & viewer
capture_device "2D9BE676-9B18-4892-B1BB-AD5749D891B5" "iphone-18-pro" \
  library capture hygiene datum model verify_preview verify_qa deliver

# 3. iPad mini (A20 Pro) — Field BIM authoring & 3rd-party review tier
capture_device "B5089577-4B7A-4C24-BD38-9A7ECDA99C77" "ipad-mini-a20-pro" \
  library hygiene datum model verify_preview deliver

# Restore only iPad Pro 11-inch (M5) booted (standard 1-sim policy)
xcrun simctl shutdown all >/dev/null 2>&1 || true
xcrun simctl boot "3746F8BE-BE2F-49B9-BEA8-FA8D3012C788" >/dev/null 2>&1 || true

echo "=== Screenshot Capture Complete ==="
ls -lh "${OUT_ROOT}/ipad-pro-11-m5" "${OUT_ROOT}/iphone-18-pro" "${OUT_ROOT}/ipad-mini-a20-pro"
