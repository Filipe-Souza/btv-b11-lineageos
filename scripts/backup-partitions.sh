#!/usr/bin/env bash
# Read-only dump of the BTV B11's STOCK eMMC partitions through u-boot's USB burning mode.
# Uses only `update mread` (reads). Nothing is written to the box.
#
# Usage: backup-partitions.sh [partition ...]
#   no arguments = every firmware partition (about 2 GB); add `cache data` for user data (+13 GB, ~25 min)
#
# The table is the stock Android 9 layout (PPR1.180610.011.20200807), sizes in KiB from
# /proc/partitions. It does NOT describe the layout after LineageOS is installed.
# `reserved` (64 MiB: device keys, MAC addresses) cannot be read this way: mread answers
# "ERR: ReadMediaFile failed!". The device tree inside it is read separately as _aml_dtb.
#
# The dumps contain your accounts and device identifiers. Keep them private.
set -u
. "$(dirname "$0")/env.sh"
OUT="$B11_BACKUP/images"; mkdir -p "$OUT"

TABLE="bootloader:4096 env:8192 logo:8192 recovery:24576 misc:8192 dtbo:8192
cri_data:8192 param:16384 boot:16384 rsv:16384 metadata:16384 vbmeta:2048 tee:32768
vendor:393216 odm:65536 system:1310720 product:131072 cache:1146880 data:11929600"
DEFAULT="bootloader env logo recovery misc dtbo cri_data param boot rsv metadata vbmeta tee vendor odm system product"

WANT="${*:-$DEFAULT}"
"$UPDATE" identify 7 2>&1 | tail -1
rc=0
for p in $WANT; do
  kb=$(printf '%s\n' $TABLE | awk -F: -v p="$p" '$1==p{print $2}')
  [ -n "$kb" ] || { echo "unknown partition: $p"; rc=1; continue; }
  size=$(printf '0x%x' $((kb * 1024)))
  f="$OUT/$p.img"
  echo "== $p ($kb KiB, $size)"
  "$UPDATE" mread store "$p" normal "$size" "$f" 2>&1 | tr '\r' '\n' | tail -1
  got=$(stat -c %s "$f" 2>/dev/null || echo 0)
  if [ "$got" -eq $((kb * 1024)) ]; then echo "   ok $got bytes"; else echo "   FAILED: got $got bytes, wanted $((kb * 1024))"; rc=1; fi
done
if [ $# -eq 0 ]; then
  echo "== device tree (_aml_dtb, 256 KiB)"
  "$UPDATE" mread store _aml_dtb normal 0x40000 "$OUT/dtb.img" 2>&1 | tr '\r' '\n' | tail -1
fi
( cd "$OUT" && sha256sum *.img > SHA256SUMS )
exit $rc
