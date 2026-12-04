#!/usr/bin/env bash
# Build the BTV B11 images from the upstream X96 Air P2 release. Touches no device.
#
# Inputs  (local/upstream, see fetch-upstream.sh): aml_install_package.img, the LineageOS zip
# Outputs (local/out):
#   b11.dtb                      B11 device tree, padded to the size of the original
#   boot-install.img             boot image from the install package, B11 device tree swapped in
#   recovery.img                 LineageOS recovery, B11 device tree swapped in
#   u-boot.bin                   the ROM's bootloader, unmodified (copied out of the install package)
#   dtbo.img logo.img vbmeta.img super.img misc.img   unmodified, copied out of the install package
#   lineage-22.2-20260611-UNOFFICIAL-b11.zip          ROM zip with boot.img and dtb.img replaced
set -euo pipefail
. "$(dirname "$0")/env.sh"
S="$B11_ROOT/scripts"
U="$B11_WORK/unpacked"
mkdir -p "$B11_OUT" "$B11_WORK/zip"

# 1. Unpack the Amlogic install package.
if [ ! -f "$U/meson1.dtb" ]; then
  mkdir -p "$U"
  "$PACKER" -d "$B11_UPSTREAM/$INSTALL_IMG" "$U" | tail -1
fi
ROM_DTB="$U/meson1.dtb"
SIZE=$(stat -c %s "$ROM_DTB")

# 2. Device tree: decompile, patch, recompile padded to the original size.
"$DTC" -I dtb -O dts -q -o "$B11_WORK/rom.dts" "$ROM_DTB"
python3 -I "$S/patch_dts.py" "$B11_WORK/rom.dts" "$B11_WORK/b11.dts"
"$DTC" -I dts -O dtb -q -S "$SIZE" -o "$B11_OUT/b11.dtb" "$B11_WORK/b11.dts"
[ "$(stat -c %s "$B11_OUT/b11.dtb")" = "$SIZE" ] || { echo "padded dtb has the wrong size" >&2; exit 1; }
if ! diff -q "$B11_WORK/b11.dts" "$B11_ROOT/dts/b11.dts" >/dev/null; then
  echo "NOTE: generated b11.dts differs from dts/b11.dts in the repository (different upstream or dtc?)"
fi

# 3. Images flashed over USB.
python3 -I "$S/swap_dtb.py" "$ROM_DTB" "$B11_OUT/b11.dtb" "$U/boot.PARTITION"     "$B11_OUT/boot-install.img"
python3 -I "$S/swap_dtb.py" "$ROM_DTB" "$B11_OUT/b11.dtb" "$U/recovery.PARTITION" "$B11_OUT/recovery.img"
cp "$U/DDR.USB" "$B11_OUT/u-boot.bin"
for p in dtbo logo vbmeta super misc; do cp "$U/$p.PARTITION" "$B11_OUT/$p.img"; done

# 4. ROM zip: its boot.img and dtb.img would put the 4 GB device tree back, so replace both.
Z="$B11_OUT/${ROM_ZIP/x96air_p2/b11}"
( cd "$B11_WORK/zip"
  unzip -o -q "$B11_UPSTREAM/$ROM_ZIP" boot.img dtb.img
  cmp -s dtb.img "$ROM_DTB" || { echo "zip dtb.img differs from the install package's device tree" >&2; exit 1; }
  python3 -I "$S/swap_dtb.py" "$ROM_DTB" "$B11_OUT/b11.dtb" boot.img boot.img
  cp "$B11_OUT/b11.dtb" dtb.img
  cp "$B11_UPSTREAM/$ROM_ZIP" "$Z"
  zip -q "$Z" boot.img dtb.img )
unzip -tq "$Z" | tail -1

( cd "$B11_OUT" && sha256sum b11.dtb boot-install.img recovery.img u-boot.bin "$(basename "$Z")" )
echo "built in $B11_OUT"
