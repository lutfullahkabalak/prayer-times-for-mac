#!/bin/bash
set -euo pipefail

# Captures the panel and settings in the given languages (default: tr,en) as PNG files.
# Usage: scripts/snapshots.sh <output folder> [languages]
# SNAPSHOT_LOGIN=1 shows the open-at-login suggestion, SNAPSHOT_MANUAL=1 the manual location.
# Uses a separate bundle id and no sandbox, so the installed app and its settings are not touched.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:?output folder}"
mkdir -p "$OUT"
cd "$ROOT"
TEST_RUNNER_SNAPSHOT_DIR="$(cd "$OUT" && pwd)" TEST_RUNNER_SNAPSHOT_LANGS="${2:-tr,en}" \
TEST_RUNNER_SNAPSHOT_LOGIN="${SNAPSHOT_LOGIN:-}" TEST_RUNNER_SNAPSHOT_MANUAL="${SNAPSHOT_MANUAL:-}" \
xcodebuild -scheme PrayerTimes -destination 'platform=macOS' -derivedDataPath build/snapshots \
  PRODUCT_BUNDLE_IDENTIFIER=com.lutfullahkabalak.prayertimes.snapshots \
  ENABLE_APP_SANDBOX=NO CODE_SIGN_ENTITLEMENTS="" \
  -only-testing:PrayerTimesTests/SnapshotTests test
