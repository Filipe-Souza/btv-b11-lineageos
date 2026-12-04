#!/usr/bin/env bash
# Flash the LineageOS install stage to a BTV B11 over USB, one explicit step at a time.
#
# This is a transcription of the commands that were run by hand on one box (see
# docs/usb-flash-session.log). The script as a whole has NOT been run end to end. Read it, and
# run the steps in order, checking the output of each before the next.
#
# Prerequisites: scripts/setup-tools.sh, fetch-upstream.sh, build-b11.sh, a full backup
# (backup-partitions.sh), and the box in u-boot burning mode (watch-usb.py, identify 0-7-0-16).
#
#   flash-usb.sh layout          write the B11 device tree + ROM partition layout, boot chain images
#   flash-usb.sh to-bootrom      erase the eMMC bootloader and reset into the SoC boot ROM   (destructive)
#   flash-usb.sh ram-boot [FILE] load a bootloader into RAM (default: the ROM's u-boot.bin)  (writes nothing)
#   flash-usb.sh bootloader      write the ROM's bootloader to eMMC and read it back
#   flash-usb.sh env             ROM bootloader defaults + keep "reset button = USB mode"
#   flash-usb.sh reset           reboot the box
#
# Order used on the reference box:  layout -> to-bootrom -> ram-boot -> bootloader -> env -> reset
# then, in the LineageOS recovery, install the zips from an SD card (README, "Install").
#
# If ram-boot does not come up with the ROM's bootloader, load your own backup instead and write
# it back:   flash-usb.sh ram-boot local/backup/images/bootloader.img
#            . scripts/env.sh && "$UPDATE" partition bootloader local/backup/images/bootloader.img
# That restore path was never needed on the reference box and is untested.
set -u
. "$(dirname "$0")/env.sh"
O="$B11_OUT"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

r() { # run one update command, print its last line, fail on ERR
  echo "\$ update $*"
  local out; out=$("$UPDATE" "$@" 2>&1 | tr '\r' '\n')
  echo "$out" | grep -vE "loading %|^$" | tail -1
  if echo "$out" | grep -q "ERR"; then return 1; fi
}
bulk() { # the tool truncates bulkcmd strings at about 64 characters; keep every command short
  [ ${#1} -le 60 ] || { echo "bulkcmd too long (${#1} chars): $1" >&2; return 1; }
  r bulkcmd "$1"
}
confirm() {
  printf '%s\nType YES to continue: ' "$1"; read -r a; [ "$a" = YES ] || { echo aborted; exit 1; }
}
need() { for f in "$@"; do [ -f "$f" ] || { echo "missing $f (run scripts/build-b11.sh)" >&2; exit 1; }; done; }
readback() { # partition file
  local sz; sz=$(printf '0x%x' "$(stat -c %s "$2")")
  "$UPDATE" mread store "$1" normal "$sz" "$TMP/rb.img" >/dev/null 2>&1
  cmp -s "$2" "$TMP/rb.img" && echo "   $1 read back identical" || { echo "   $1 READ-BACK MISMATCH"; return 1; }
}

case "${1:-}" in
layout)
  need "$O/b11.dtb" "$O/boot-install.img" "$O/recovery.img" "$O/dtbo.img" "$O/logo.img" "$O/super.img" "$O/vbmeta.img" "$O/misc.img"
  confirm "This replaces the partition layout and boot chain. The stock Android will no longer boot."
  bulk "echo 12345" || exit 1
  r mwrite "$O/b11.dtb" mem dtb normal || exit 1      # device tree into RAM: defines the partition table
  bulk "disk_initial 0" || exit 1                      # 0 = create layout without erasing (keeps `reserved`)
  r partition _aml_dtb "$O/b11.dtb" || exit 1
  r partition boot "$O/boot-install.img" normal || exit 1
  for p in dtbo logo recovery super vbmeta misc; do r partition "$p" "$O/$p.img" normal || exit 1; done
  readback boot "$O/boot-install.img"; readback recovery "$O/recovery.img"
  ;;
to-bootrom)
  confirm "This erases the bootloader on the eMMC. The box will only start from USB until one is written back."
  bulk "bootloader_is_old"; bulk "erase_bootloader"
  "$UPDATE" bulkcmd "reset" >/dev/null 2>&1          # the reply is lost because the box resets
  echo "wait ~10 s, then: update identify 7   (expect 3-2-0-0-0-0-0)"
  ;;
ram-boot)
  F="${2:-$O/u-boot.bin}"; need "$F"
  r write "$F" 0xfffa0000 0x10000 || exit 1           # first 64 KiB = BL2 (DDR init), as flash-tool does for g12a/sm1
  r run 0xfffa0000 || exit 1
  python3 -I -c "import time; time.sleep(8)"
  "$UPDATE" identify 7 2>&1 | tail -1                 # expect 0-0-1-8-0-1-0
  r bl2_boot "$F" || exit 1
  python3 -I -c "import time; time.sleep(10)"
  "$UPDATE" identify 7 2>&1 | tail -1                 # expect 0-7-0-16-0-0-0: DDR init worked, u-boot is up
  bulk "echo 12345"
  ;;
bootloader)
  need "$O/u-boot.bin" "$O/b11.dtb" "$O/misc.img"
  confirm "This writes the ROM's bootloader to the eMMC. Only do it after ram-boot succeeded with the same file."
  r mwrite "$O/b11.dtb" mem dtb normal || exit 1
  bulk "disk_initial 0" || exit 1
  r partition _aml_dtb "$O/b11.dtb" || exit 1
  r partition bootloader "$O/u-boot.bin" || exit 1
  r partition misc "$O/misc.img" normal || exit 1      # "boot-recovery": first boot goes to the LineageOS recovery
  readback bootloader "$O/u-boot.bin"
  ;;
env)
  # ROM bootloader defaults, minus its `gpio set GPIOH_4; gpio set GPIOH_6` (X96 Air board pins,
  # purpose on the B11 unknown), plus `upgrade_key` so reset-at-power-on still offers USB mode
  # before falling through to recovery. Built from short pieces because of the 64-char limit.
  bulk "env default -a" || exit 1
  bulk 'setenv pb1 "run bcb_cmd"'
  bulk 'setenv pb2 "run factory_reset_poweroff_protect"'
  bulk 'setenv pb3 "run upgrade_check;run init_display"'
  bulk 'setenv pb4 "run storeargs;run upgrade_key"'
  bulk 'setenv pb5 "run recovery_key;bcb uboot-command"'
  bulk 'setenv pb6 "run switch_bootmode"'
  bulk 'setenv preboot "run pb1;run pb2;run pb3;run pb4"'
  bulk 'setenv preboot "${preboot};run pb5;run pb6"'
  bulk "setenv upgrade_step 2"
  bulk "saveenv"
  ;;
reset)
  "$UPDATE" bulkcmd "reset" >/dev/null 2>&1; echo "reset sent"
  ;;
*)
  sed -n '2,24p' "$0"; exit 2
  ;;
esac
