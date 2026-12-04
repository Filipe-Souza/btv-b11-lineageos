#!/system/bin/sh
# BTV B11 first-boot helper (runs as root on this userdebug build).
LOG=/data/local/tmp/b11-fix.log
{
  echo "=== b11-fix $(date) ==="
  echo "build: $(getprop ro.build.type) $(getprop ro.build.display.id)"
  echo "mem: $(grep MemTotal /proc/meminfo)"
  echo "-- before"
  echo "user_setup_complete=$(settings get secure user_setup_complete) device_provisioned=$(settings get global device_provisioned) tv_user_setup_complete=$(settings get secure tv_user_setup_complete) adb_enabled=$(settings get global adb_enabled)"
  dumpsys activity activities | grep -E "ResumedActivity|mFocusedApp" | head -4
  echo "-- home/setup candidates"
  cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.HOME | grep /
  pm list packages | grep -iE "setup|provision|wizard"
  echo "-- input devices"
  dumpsys input | grep -E "^ +-?[0-9]+: |Classes:|KeyLayoutFile:|Sources:" | head -60
  echo "-- adb"
  KEY="$(dirname "$0")/b11-adbkey.pub"
  if [ -f "$KEY" ]; then
    mkdir -p /data/misc/adb
    grep -qF "$(cut -d' ' -f1 "$KEY")" /data/misc/adb/adb_keys 2>/dev/null || cat "$KEY" >> /data/misc/adb/adb_keys
    chown system:shell /data/misc/adb /data/misc/adb/adb_keys; chmod 0640 /data/misc/adb/adb_keys
    restorecon -R /data/misc/adb
    echo "adb key installed: $(wc -l < /data/misc/adb/adb_keys) line(s)"
  fi
  settings put global adb_enabled 1
  setprop service.adb.tcp.port 5555
  setprop ctl.restart adbd
  sleep 3
  echo "adbd=$(getprop init.svc.adbd) port=$(getprop service.adb.tcp.port)"
  ip -4 addr show | grep inet

  if [ ! -f /data/local/tmp/b11-skip-done ] && [ "$(settings get secure user_setup_complete)" != "1" ]; then
    echo "-- skipping first-run setup"
    settings put global device_provisioned 1
    settings put secure user_setup_complete 1
    settings put secure tv_user_setup_complete 1
    for p in com.google.android.setupwizard org.lineageos.setupwizard com.google.android.tungsten.setupwraith; do
      pm path $p >/dev/null 2>&1 && pm disable-user --user 0 $p
    done
    am force-stop com.android.tv.settings
    am start -a android.intent.action.MAIN -c android.intent.category.HOME
    touch /data/local/tmp/b11-skip-done
    sleep 5
    dumpsys activity activities | grep -E "ResumedActivity|mFocusedApp" | head -4
  fi
  echo "=== done ==="
} >> "$LOG" 2>&1
# Leave a copy on any removable storage so it can be read on the computer.
for d in /mnt/media_rw/*; do [ -d "$d" ] && cp "$LOG" "$d/b11-fix.log" 2>/dev/null; done
sync
