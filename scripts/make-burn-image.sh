#!/usr/bin/env bash
# Build ONE Amlogic burn image of a finished BTV B11 LineageOS install by copying the system
# partitions off a working box. The result can be written to a B11 in a single USB burning pass
# (scripts/burn-image.sh, or Amlogic's USB Burning Tool on Windows).
#
# Usage: scripts/make-burn-image.sh <box ip>[:port] [--unrooted | --shareable]
# Output: local/burn-image/b11-lineage-22.2-<date>[-unrooted|-shareable].img  (+ .sha256)
#
# Needs a root ADB session on the box (Developer options -> Network debugging + Rooted debugging)
# and the outputs of scripts/build-b11.sh.
#
# What goes in:
#   bootloader, device tree, recovery, logo   built by build-b11.sh (ROM bootloader, B11 device tree)
#   boot                                      as found on the box (so a Magisk-patched boot stays
#                                             patched); with --unrooted, the unpatched B11 boot
#                                             from the B11 ROM zip instead
#   dtbo, vbmeta                              as found on the box, trimmed to the ROM zip's sizes
#   super                                     the whole 2 GB dynamic-partition area as found on the
#                                             box: system, vendor (with the Wi-Fi/Bluetooth firmware
#                                             if install-b11-firmware.sh was run), product and
#                                             system_ext (with the Google apps), odm, vendor_dlkm
#   misc                                      a request for the recovery to wipe data on first boot
# What does NOT go in: /data (apps you installed, accounts, settings), cache, the bootloader
# environment, and the `reserved` area with the device keys and MAC addresses.
#
# The default and --unrooted images contain Google's apps. Keep them for your own boxes; do not
# publish them.
#
# --shareable builds an image without Google's apps and without root: system, product and
# system_ext are replaced by the untouched partitions rebuilt from the upstream ROM zip, and the
# boot image is the unpatched B11 one. vendor is still taken from the box, so it carries the three
# Wi-Fi/Bluetooth firmware files from the B11's stock firmware (Broadcom's, as are the other
# firmware files the ROM already ships). odm and vendor_dlkm are untouched by any of the fixes.
set -euo pipefail
. "$(dirname "$0")/env.sh"
[ $# -ge 1 ] || { sed -n '6,8p' "$0"; exit 2; }
DEV="$1"; case "$DEV" in *:*) ;; *) DEV="$DEV:5555" ;; esac
ROOTED=1; SHARE=0
case "${2:-}" in --unrooted) ROOTED=0 ;; --shareable) ROOTED=0; SHARE=1 ;; "") ;; *) echo "unknown option $2" >&2; exit 2 ;; esac
A="adb -s $DEV"
BI="$B11_LOCAL/burn-image"; P="$BI/parts"; S="$BI/stage"
ZIP="$B11_OUT/${ROM_ZIP/x96air_p2/b11}"
for f in "$B11_OUT/u-boot.bin" "$B11_OUT/b11.dtb" "$B11_OUT/recovery.img" "$B11_OUT/logo.img" "$ZIP" \
         "$B11_WORK/unpacked/platform.conf" "$B11_WORK/unpacked/keys.conf" "$B11_WORK/unpacked/aml_sdc_burn.ini"; do
  [ -f "$f" ] || { echo "missing $f (run scripts/build-b11.sh)" >&2; exit 1; }
done
mkdir -p "$P" "$S"

# 1. Root shell; system partitions must be mounted read-only so the copy is consistent.
adb connect "$DEV" >/dev/null
$A root >/dev/null 2>&1 || true
sleep 4; adb connect "$DEV" >/dev/null
[ "$($A shell id -u | tr -d '\r')" = 0 ] || { echo "no root shell on $DEV" >&2; exit 1; }
RW="$($A shell 'mount' | grep -E ' on /(system|vendor|product|system_ext|odm|vendor_dlkm)? type (ext4|overlay) \(rw' || true)"
[ -z "$RW" ] || { echo "a system partition is mounted read-write (or an overlay is active); reboot the box first:" >&2; echo "$RW" >&2; exit 1; }

# 2. Copy and verify against checksums computed on the box (a matching earlier copy is reused).
$A shell 'for p in boot dtbo vbmeta super; do echo "$(sha256sum /dev/block/$p | cut -c1-64)  $p.img"; done' | tr -d '\r' > "$P/device.sha256"
for p in boot dtbo vbmeta super; do
  if grep " $p.img\$" "$P/device.sha256" | (cd "$P" && sha256sum -c - >/dev/null 2>&1); then
    echo "reusing $p (matches the box)"
  else
    echo "pulling $p"
    $A exec-out "dd if=/dev/block/$p bs=1048576 2>/dev/null" > "$P/$p.img"
  fi
done
( cd "$P" && sha256sum -c device.sha256 )

# 3. Stage the package.
cp "$B11_OUT/u-boot.bin" "$S/DDR.USB"
cp "$B11_OUT/b11.dtb" "$S/meson1.dtb"
cp "$B11_OUT/recovery.img" "$S/recovery.PARTITION"
cp "$B11_OUT/logo.img" "$S/logo.PARTITION"
cp "$B11_WORK/unpacked/platform.conf" "$B11_WORK/unpacked/keys.conf" "$B11_WORK/unpacked/aml_sdc_burn.ini" "$S/"
if [ $ROOTED = 1 ]; then cp "$P/boot.img" "$S/boot.PARTITION"; else unzip -p "$ZIP" boot.img > "$S/boot.PARTITION"; fi
head -c "$(unzip -p "$ZIP" dtbo.img | wc -c)"   "$P/dtbo.img"   > "$S/dtbo.PARTITION"
head -c "$(unzip -p "$ZIP" vbmeta.img | wc -c)" "$P/vbmeta.img" > "$S/vbmeta.PARTITION"
rm -f "$S/super.PARTITION"
if [ $SHARE = 1 ]; then
  # Rebuild the untouched partitions from the upstream ROM zip and write them over the box's copies.
  R="$B11_WORK/rom-parts"; mkdir -p "$R"
  for n in system product system_ext odm vendor_dlkm; do
    if [ ! -f "$R/$n.img" ]; then
      unzip -o -q "$B11_UPSTREAM/$ROM_ZIP" "$n.new.dat.br" "$n.transfer.list" -d "$R"
      "$BROTLI" -d -f "$R/$n.new.dat.br" -o "$R/$n.new.dat"
      python3 -I "$B11_ROOT/scripts/sdat2img.py" "$R/$n.transfer.list" "$R/$n.new.dat" "$R/$n.img"
      rm -f "$R/$n.new.dat" "$R/$n.new.dat.br"
    fi
  done
  cp "$P/super.img" "$S/super.PARTITION"
  python3 -I "$B11_ROOT/scripts/super_replace.py" "$S/super.PARTITION" \
    system="$R/system.img" product="$R/product.img" system_ext="$R/system_ext.img" odm="$R/odm.img" vendor_dlkm="$R/vendor_dlkm.img"
else
  ln -f "$P/super.img" "$S/super.PARTITION" 2>/dev/null || cp "$P/super.img" "$S/super.PARTITION"
fi
# Both boot images must carry the B11 device tree (twice each); a wrong one hangs on the logo.
python3 -I - "$B11_OUT/b11.dtb" "$S/boot.PARTITION" "$S/recovery.PARTITION" <<'EOF'
import sys
dtb = open(sys.argv[1], "rb").read()
for p in sys.argv[2:]:
    n = open(p, "rb").read().count(dtb)
    if n != 2:
        sys.exit(f"{p}: expected 2 copies of the B11 device tree, found {n}")
print("device tree check ok")
EOF
# misc: bootloader control block asking the recovery to wipe data, then boot the system.
python3 -I - "$S/misc.PARTITION" <<'EOF'
import sys
bcb = bytearray(2048)
bcb[0:13] = b"boot-recovery"                       # command[32]
rec = b"recovery\n--wipe_data\n"                   # recovery[768] at offset 64
bcb[64:64 + len(rec)] = rec
open(sys.argv[1], "wb").write(bcb)
EOF
cat > "$S/image.cfg" <<'EOF'
[LIST_NORMAL]
file="DDR.USB"		main_type="USB"		sub_type="DDR"
file="DDR.USB"		main_type="USB"		sub_type="UBOOT"
file="DDR.USB"		main_type="UBOOT"		sub_type="aml_sdc_burn"
file="aml_sdc_burn.ini"		main_type="ini"		sub_type="aml_sdc_burn"
file="keys.conf"		main_type="conf"		sub_type="keys"
file="meson1.dtb"		main_type="dtb"		sub_type="meson1"
file="platform.conf"		main_type="conf"		sub_type="platform"
file="meson1.dtb"		main_type="PARTITION"		sub_type="_aml_dtb"
file="boot.PARTITION"		main_type="PARTITION"		sub_type="boot"
file="DDR.USB"		main_type="PARTITION"		sub_type="bootloader"
file="dtbo.PARTITION"		main_type="PARTITION"		sub_type="dtbo"
file="logo.PARTITION"		main_type="PARTITION"		sub_type="logo"
file="recovery.PARTITION"		main_type="PARTITION"		sub_type="recovery"
file="super.PARTITION"		main_type="PARTITION"		sub_type="super"
file="vbmeta.PARTITION"		main_type="PARTITION"		sub_type="vbmeta"
file="misc.PARTITION"		main_type="PARTITION"		sub_type="misc"

[LIST_VERIFY]
EOF

# 4. Pack, then unpack again and compare every member.
SUFFIX=""; [ $ROOTED = 1 ] || SUFFIX="-unrooted"; [ $SHARE = 0 ] || SUFFIX="-shareable"
NAME="b11-lineage-22.2-$(date +%Y%m%d)$SUFFIX.img"
"$PACKER" -r "$S/image.cfg" "$S" "$BI/$NAME" | tail -2
V="$BI/verify"; rm -rf "$V"; mkdir -p "$V"
"$PACKER" -d "$BI/$NAME" "$V" | tail -1
# The unpacker writes the device tree as _aml_dtb.PARTITION (both dtb entries share one file).
cmp -s "$S/meson1.dtb" "$V/_aml_dtb.PARTITION" || { echo "VERIFY FAILED: device tree" >&2; exit 1; }
[ "$(grep -c 'main_type="dtb"' "$V/image.cfg")" = 1 ] || { echo "VERIFY FAILED: dtb entry missing" >&2; exit 1; }
for f in DDR.USB boot.PARTITION dtbo.PARTITION logo.PARTITION recovery.PARTITION super.PARTITION vbmeta.PARTITION misc.PARTITION; do
  cmp -s "$S/$f" "$V/$f" || { echo "VERIFY FAILED: $f" >&2; exit 1; }
done
rm -rf "$V"
( cd "$BI" && sha256sum "$NAME" | tee "$NAME.sha256" )
ls -l "$BI/$NAME"
echo "built $BI/$NAME  (boot image: $([ $ROOTED = 1 ] && echo 'as on the box' || echo 'unpatched B11 boot'); Google apps: $([ $SHARE = 1 ] && echo 'removed' || echo 'as on the box'))"
