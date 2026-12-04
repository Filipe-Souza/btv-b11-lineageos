#!/usr/bin/env python3
"""Catch the box the moment it enters Amlogic USB burning mode (1b8e:c003) and keep it there.

Usage: . scripts/env.sh && scripts/watch-usb.py [seconds]      (default 540)

Holding reset at power-on makes u-boot run `update 1000`: it offers USB burning mode for about one
second and continues booting if no host tool talks to it. Start this watcher FIRST, then power the
box on with reset held. It polls sysfs every 50 ms, and on appearance sends `identify` and a
harmless `echo`, after which the box stays in burning mode. Nothing is written to the box.

identify answers seen on this box:
  0-7-0-16-0-0-0   u-boot burning mode (stock or ROM bootloader): bulkcmd / mread / partition work
  3-2-0-0-0-0-0    SoC boot ROM (no bootloader on eMMC): a bootloader must be loaded into RAM first
  0-0-1-8-0-1-0    BL2 running from RAM, waiting for the full bootloader
"""
import glob
import os
import subprocess
import sys
import time

UPDATE = os.environ.get("UPDATE")
if not UPDATE or not os.path.exists(UPDATE):
    sys.exit("UPDATE is not set; run `. scripts/env.sh` first (and scripts/setup-tools.sh once)")
LIMIT = int(sys.argv[1]) if len(sys.argv) > 1 else 540


def present():
    seen = []
    for d in glob.glob("/sys/bus/usb/devices/*/idVendor"):
        try:
            seen.append(open(d).read().strip() + ":" + open(d.replace("idVendor", "idProduct")).read().strip())
        except OSError:
            pass
    return seen


def run(*args):
    try:
        r = subprocess.run([UPDATE, *args], capture_output=True, text=True, timeout=20)
        lines = [l for l in (r.stdout + r.stderr).replace("\r", "\n").splitlines() if l.strip()]
        return lines[-1] if lines else "(no output)"
    except subprocess.TimeoutExpired:
        return "(timed out)"


baseline = set(present())
start = time.time()
print(f"watching for 1b8e:c003 for {LIMIT}s; power the box on with reset held now", flush=True)
while time.time() - start < LIMIT:
    now = present()
    if "1b8e:c003" in now:
        print(f"APPEARED at {time.strftime('%T')}", flush=True)
        print("identify:", run("identify", "7"), flush=True)  # note: identify exits non-zero even on success
        print("echo:", run("bulkcmd", "echo 12345"), flush=True)
        time.sleep(4)
        print("still present after 4s:", "1b8e:c003" in present(), flush=True)
        sys.exit(0)
    new = [d for d in now if d not in baseline]
    if new:
        print(f"other new USB device at {time.strftime('%T')}: {new}", flush=True)
        baseline |= set(new)
    time.sleep(0.05)
print(f"nothing appeared in {LIMIT}s")
sys.exit(1)
