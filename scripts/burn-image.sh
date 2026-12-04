#!/usr/bin/env bash
# Write a burn image made by make-burn-image.sh to a BTV B11 over USB, in one pass.
#
# Usage: scripts/burn-image.sh local/burn-image/b11-lineage-22.2-<date>.img
#
# UNTESTED: the image and this script have not been burned to a box yet. The individual steps are
# the ones proven by hand on the reference box (see flash-usb.sh), but this exact sequence, through
# Khadas' flash-tool, has never run on a B11. Have a backup (backup-partitions.sh) first.
#
# Before running: put the box in USB burning mode (start scripts/watch-usb.py, then power the box
# on with reset held; identify must answer 0-7-0-16-0-0-0).
#
# What happens:
#   1. Khadas flash-tool resets the box into the SoC boot ROM, loads the image's bootloader into
#      RAM, creates the partition layout from the image's device tree WITHOUT erasing
#      (no --wipe, i.e. `disk_initial 0`, which is what kept the device keys on the reference box),
#      and writes bootloader, device tree, boot, recovery, logo, dtbo, vbmeta, super and misc.
#   2. flash-usb.sh env sets the bootloader environment used on the reference box, so that
#      reset-at-power-on keeps offering USB mode.
#   3. Reset. The image's misc partition asks the LineageOS recovery to wipe data, after which the
#      box should boot into a fresh system. If the recovery stops at its menu instead, choose
#      Factory reset -> Format data/factory reset, then Reboot system now.
set -euo pipefail
. "$(dirname "$0")/env.sh"
IMG="${1:-}"
[ -f "$IMG" ] || { sed -n '2,5p' "$0"; exit 2; }
if [ -f "$IMG.sha256" ]; then ( cd "$(dirname "$IMG")" && sha256sum -c "$(basename "$IMG").sha256" ); fi
"$UPDATE" identify 7 2>&1 | tail -1 || true
printf 'This overwrites the system on the connected box with %s.\nType YES to continue: ' "$(basename "$IMG")"
read -r a; [ "$a" = YES ] || { echo aborted; exit 1; }

"$B11_TOOLS/khadas-utils/aml-flash-tool/flash-tool" --img="$IMG" --parts=all --soc=g12a --reset=n
"$B11_ROOT/scripts/flash-usb.sh" env
"$B11_ROOT/scripts/flash-usb.sh" reset
echo "Done. First boot: recovery wipes data, then the system starts (allow several minutes)."
