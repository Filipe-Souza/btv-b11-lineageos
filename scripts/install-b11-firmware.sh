#!/usr/bin/env bash
# Install the BTV B11's Wi-Fi firmware and Bluetooth patch into the running LineageOS system.
#
# Usage: scripts/install-b11-firmware.sh <box ip>[:port]        (port defaults to 5555)
#
# The B11's radio is a Broadcom BCM43430 rev 1 (AP6212A module, SDIO 02d0:a9a6). The ROM's driver
# detects it and asks for files the ROM does not ship:
#   Wi-Fi      /vendor/firmware/wifi/fw_bcm43438a1.bin + nvram_ap6212a.txt
#   Bluetooth  /vendor/etc/bluetooth/BCM43430A1.hcd   (without it the HAL falls back to
#              BCM43430B0.hcd, which is for a different chip revision, and the stack times out)
# Both are taken from YOUR stock backup (local/backup/images/vendor.img, see backup-partitions.sh);
# the firmware is Broadcom's and is not redistributed here.
#
# Needs: Developer options -> Network debugging and Rooted debugging on the box, and `debugfs`
# (e2fsprogs) on the host. The script is safe to run again.
#
# What it changes on the box, all inside the vendor partition:
#   - removes fw_bcm4356a2_ag_p2p.bin, a byte-identical copy of fw_bcm4356a2_ag.bin for a chip the
#     B11 does not have, because the partition has only ~300 KB free
#   - adds the three files above with the same owner, mode and SELinux label as their neighbours
# `adb remount` is NOT used: on this ROM its overlay is not re-applied at boot, so files written
# that way vanish after a reboot.
set -euo pipefail
. "$(dirname "$0")/env.sh"
[ $# -eq 1 ] || { sed -n '2,5p' "$0"; exit 2; }
DEV="$1"; case "$DEV" in *:*) ;; *) DEV="$DEV:5555" ;; esac
A="adb -s $DEV"
VIMG="$B11_BACKUP/images/vendor.img"
FW="$B11_LOCAL/b11-firmware"
[ -f "$VIMG" ] || { echo "missing $VIMG (stock vendor partition backup)" >&2; exit 1; }
command -v debugfs >/dev/null || { echo "debugfs not found (install e2fsprogs)" >&2; exit 1; }

# 1. Extract from the stock vendor image (no root needed).
mkdir -p "$FW/wifi" "$FW/bluetooth"
debugfs -R "dump /etc/wifi/6212/fw_bcm43438a1.bin $FW/wifi/fw_bcm43438a1.bin" "$VIMG" 2>/dev/null
debugfs -R "dump /etc/wifi/6212/nvram_ap6212a.txt $FW/wifi/nvram_ap6212a.txt" "$VIMG" 2>/dev/null
debugfs -R "dump /etc/bluetooth/BCM43438A1.hcd $FW/bluetooth/BCM43438A1.hcd" "$VIMG" 2>/dev/null
for f in wifi/fw_bcm43438a1.bin wifi/nvram_ap6212a.txt bluetooth/BCM43438A1.hcd; do
  [ -s "$FW/$f" ] || { echo "could not extract $f from the stock image" >&2; exit 1; }
done
# Reference box: fw e831de2226fe77fe..., nvram a636a0001316bb3f..., hcd 6b25ce49a3773373...
( cd "$FW" && sha256sum wifi/fw_bcm43438a1.bin wifi/nvram_ap6212a.txt bluetooth/BCM43438A1.hcd )

# 2. Root shell on the box.
adb connect "$DEV" >/dev/null
$A root >/dev/null 2>&1 || true
sleep 4; adb connect "$DEV" >/dev/null
[ "$($A shell id -u | tr -d '\r')" = 0 ] || { echo "no root shell: enable Rooted debugging in Developer options" >&2; exit 1; }
CHIP="$($A shell 'cat /sys/bus/sdio/devices/*/vendor /sys/bus/sdio/devices/*/device 2>/dev/null' | sort -u | tr -d '\r' | tr '\n' ' ')"
case "$CHIP" in *0x02d0*0xa9a6*|*0xa9a6*0x02d0*) ;; *) echo "this box's SDIO chip is '$CHIP', not 02d0:a9a6; stopping" >&2; exit 1 ;; esac

# 3. Copy via /data (adb push straight into /vendor is refused), then write as root.
$A shell 'rm -rf /data/local/tmp/b11fw; mkdir -p /data/local/tmp/b11fw'
$A push "$FW/wifi/fw_bcm43438a1.bin" "$FW/wifi/nvram_ap6212a.txt" "$FW/bluetooth/BCM43438A1.hcd" /data/local/tmp/b11fw/ | tail -1
$A shell '
set -e
BLK=$(mount | grep " on /vendor type ext4" | cut -d" " -f1)
[ -n "$BLK" ] || { echo "vendor is not a plain ext4 mount (overlay active? reboot first)"; exit 1; }
DM=$(basename "$BLK")
cmd wifi set-wifi-enabled disabled >/dev/null 2>&1 || true
cmd bluetooth_manager disable >/dev/null 2>&1 || true
blockdev --setrw "$BLK"
mount -o remount,rw /vendor
# ext4 keeps ~2% of the blocks back (492 here), more than this partition has free: without this
# every write fails with "No space left on device" and leaves a 0-byte file. Runtime-only setting.
echo 0 > /sys/fs/ext4/$DM/reserved_clusters
W=/vendor/firmware/wifi; B=/vendor/etc/bluetooth
if [ -f $W/fw_bcm4356a2_ag_p2p.bin ] && cmp -s $W/fw_bcm4356a2_ag_p2p.bin $W/fw_bcm4356a2_ag.bin; then rm $W/fw_bcm4356a2_ag_p2p.bin; fi
cat /data/local/tmp/b11fw/fw_bcm43438a1.bin > $W/fw_bcm43438a1.bin
cat /data/local/tmp/b11fw/nvram_ap6212a.txt > $W/nvram_ap6212a.txt
cat /data/local/tmp/b11fw/BCM43438A1.hcd    > $B/BCM43430A1.hcd
chown root:root $W/fw_bcm43438a1.bin $W/nvram_ap6212a.txt $B/BCM43430A1.hcd
chmod 0644      $W/fw_bcm43438a1.bin $W/nvram_ap6212a.txt $B/BCM43430A1.hcd
chcon u:object_r:vendor_file:s0         $W/fw_bcm43438a1.bin $W/nvram_ap6212a.txt
chcon u:object_r:vendor_configs_file:s0 $B/BCM43430A1.hcd
sync
sha256sum $W/fw_bcm43438a1.bin $W/nvram_ap6212a.txt $B/BCM43430A1.hcd
mount -o remount,ro /vendor
rm -rf /data/local/tmp/b11fw
'
echo "Installed. Compare the checksums above with the ones printed in step 1, then reboot the box:"
echo "  adb -s $DEV reboot"
echo "After the reboot Wi-Fi and Bluetooth can be switched on in Settings."
