#!/usr/bin/env bash
# Build the first-boot fix package for the LineageOS recovery.
#
# Usage: fix-package/build.sh [ADB_PUBLIC_KEY]     (default: ~/.android/adbkey.pub)
# Output: local/out/b11-fix.zip
#
# The package contains YOUR adb public key, so only your computer is authorised. Do not share the
# built zip. The static ARM toybox is taken from the MindTheGapps zip (local/upstream) at build
# time and is not part of this repository.
set -euo pipefail
. "$(dirname "$0")/../scripts/env.sh"
KEY="${1:-$HOME/.android/adbkey.pub}"
[ -f "$KEY" ] || { echo "no adb public key at $KEY (run 'adb start-server' once to create one)" >&2; exit 1; }
[ -f "$B11_UPSTREAM/$GAPPS_ZIP" ] || { echo "missing $GAPPS_ZIP (run scripts/fetch-upstream.sh)" >&2; exit 1; }

W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
cp -r "$B11_ROOT/fix-package/META-INF" "$B11_ROOT/fix-package/b11-adb.rc" "$B11_ROOT/fix-package/b11-fix.sh" "$W/"
cp "$KEY" "$W/adb_keys"
unzip -o -q -j "$B11_UPSTREAM/$GAPPS_ZIP" toybox -d "$W"
mkdir -p "$B11_OUT"; rm -f "$B11_OUT/b11-fix.zip"
( cd "$W" && zip -q -r "$B11_OUT/b11-fix.zip" META-INF toybox adb_keys b11-adb.rc b11-fix.sh )
unzip -l "$B11_OUT/b11-fix.zip" | tail -1
echo "built $B11_OUT/b11-fix.zip"
