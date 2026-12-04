#!/usr/bin/env python3
"""Measure the Android TV launchers installed on the box, one by one, the same way.

Usage: bench_launchers.py <adb serial> <apk dir> <out dir>

Per launcher: cold start time (3 runs, `am start -W`), memory (PSS of all its processes after 20 s
idle), idle CPU over 10 s, and frame statistics plus CPU while 36 D-pad presses are injected.
The default Home is left as the LineageOS launcher; each candidate is started explicitly.
"""
import json
import re
import statistics
import subprocess
import sys
import time

SERIAL, APKDIR, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
STOCK = ("org.lineageos.tv.launcher", "org.lineageos.tv.launcher/.MainActivity")
CANDIDATES = [  # name, package, apk file (None = already on the box)
    ("LineageOS TV launcher (stock)", "org.lineageos.tv.launcher", None),
    ("Projectivy 4.74", "com.spocky.projengmenu", "miproja1__ProjectivyLauncher-4.74-c101-xda-release.apk"),
    ("Arc Launcher 1.3.0", "com.omeda.arc", "arclauncher__arclauncher-1.3.0-armeabi-v7a.apk"),
    ("FLauncher 2025.07.001", "me.efesser.flauncher", "flauncher__flauncher-armeabi-v7a-release.apk"),
    ("LeanbackOnFire 1.63", "com.amazon.tv.leanbacklauncher", "LeanbackLauncher__LeanbackOnFire_v1.63-release.apk"),
    ("aLauncher 0.0.4", "org.mywire.alauncher", "aLauncher__app-armeabi-v7a-release.apk"),
]
ALL_PKGS = [c[1] for c in CANDIDATES]


def sh(cmd, timeout=60):
    try:
        r = subprocess.run(["adb", "-s", SERIAL, "shell", cmd], capture_output=True, text=True, timeout=timeout)
        return r.stdout
    except subprocess.TimeoutExpired:
        print(f"   TIMEOUT: {cmd[:60]}", flush=True)
        subprocess.run(["adb", "connect", SERIAL], capture_output=True, timeout=20)
        return ""


def home_component(pkg):
    for cat in ("HOME", "LEANBACK_LAUNCHER", "LAUNCHER"):
        out = sh(f"cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.{cat} {pkg}")
        last = [l.strip() for l in out.splitlines() if "/" in l]
        if last and last[-1].startswith(pkg + "/"):
            return last[-1]
    return None


def pids(pkg):
    out = sh(f"ps -A -o PID,NAME | grep -F {pkg}")
    return [int(l.split()[0]) for l in out.splitlines() if l.split() and l.split()[0].isdigit()]


def cpu_ticks(pkg):
    total = 0
    for p in pids(pkg):
        s = sh(f"cat /proc/{p}/stat 2>/dev/null")
        if s:
            f = s.rsplit(")", 1)[1].split()
            total += int(f[11]) + int(f[12])
    return total


def pss_kb(pkg):
    out = sh("dumpsys meminfo -c", timeout=120)
    total = 0
    for l in out.splitlines():
        if l.startswith("proc,") and pkg in l:
            parts = l.split(",")
            try:
                total += int(parts[4])
            except (IndexError, ValueError):
                pass
    return total


def mem_available_kb():
    m = re.search(r"MemAvailable:\s+(\d+)", sh("cat /proc/meminfo"))
    return int(m.group(1)) if m else None


def gfx(pkg):
    out = sh(f"dumpsys gfxinfo {pkg}")
    def num(pat):
        m = re.search(pat, out)
        return m.group(1) if m else None
    return {
        "frames": num(r"Total frames rendered: (\d+)"),
        "janky": num(r"Janky frames: (\d+ \([\d.]+%\))"),
        "p50_ms": num(r"50th percentile: (\d+)ms"),
        "p90_ms": num(r"90th percentile: (\d+)ms"),
        "p99_ms": num(r"99th percentile: (\d+)ms"),
    }


def back_to_stock(stop=None):
    sh(f"cmd package set-home-activity {STOCK[1]} >/dev/null 2>&1; am start -n {STOCK[1]} >/dev/null 2>&1")
    if stop and stop != STOCK[0]:
        sh(f"am force-stop {stop}")
    time.sleep(2)


results = []
for name, pkg, apk in CANDIDATES:
    r = {"name": name, "package": pkg}
    print(f"=== {name}", flush=True)
    if apk:
        import os
        r["apk_mb"] = round(os.path.getsize(f"{APKDIR}/{apk}") / 1048576, 1)
    comp = home_component(pkg)
    r["component"] = comp
    if not comp:
        results.append(r)
        continue
    # equal footing: nothing else from the test set running, caches dropped
    for other in ALL_PKGS:
        if other not in (pkg, STOCK[0]):
            sh(f"am force-stop {other}")
    back_to_stock()
    starts = []
    for _ in range(3):
        sh(f"am force-stop {pkg}")
        time.sleep(4)
        out = sh(f"am start -S -W -n {comp}")
        m = re.search(r"TotalTime: (\d+)", out)
        if m:
            starts.append(int(m.group(1)))
        time.sleep(6)
    r["cold_start_ms"] = starts
    r["cold_start_median_ms"] = int(statistics.median(starts)) if starts else None
    time.sleep(20)
    focus = sh("dumpsys activity activities | grep -m1 ResumedActivity")
    r["foreground"] = focus.strip()[-70:]
    r["pss_mb"] = round(pss_kb(pkg) / 1024, 1)
    r["mem_available_mb"] = round((mem_available_kb() or 0) / 1024)
    hz = 100
    t0 = cpu_ticks(pkg); time.sleep(10); t1 = cpu_ticks(pkg)
    r["idle_cpu_pct_of_core"] = round((t1 - t0) / hz / 10 * 100, 1)
    subprocess.run(f"adb -s {SERIAL} exec-out screencap -p > '{OUT}/{pkg}.png'", shell=True, timeout=60)
    sh(f"dumpsys gfxinfo {pkg} reset >/dev/null")
    keys = ["DPAD_RIGHT"] * 6 + ["DPAD_DOWN"] * 3 + ["DPAD_LEFT"] * 6 + ["DPAD_DOWN"] * 3 + ["DPAD_RIGHT"] * 6 + ["DPAD_UP"] * 6 + ["DPAD_LEFT"] * 6
    t0 = cpu_ticks(pkg); w0 = time.time()
    for k in keys:
        sh(f"input keyevent {k}")
        time.sleep(0.25)
    wall = time.time() - w0
    t1 = cpu_ticks(pkg)
    r["nav_cpu_pct_of_core"] = round((t1 - t0) / hz / wall * 100, 1)
    r["nav_seconds"] = round(wall, 1)
    r["gfx"] = gfx(pkg)
    r["pss_after_nav_mb"] = round(pss_kb(pkg) / 1024, 1)
    subprocess.run(f"adb -s {SERIAL} exec-out screencap -p > '{OUT}/{pkg}-after-nav.png'", shell=True, timeout=60)
    print("  ", json.dumps({k: v for k, v in r.items() if k not in ("name", "package")}), flush=True)
    results.append(r)
    back_to_stock(stop=pkg)

json.dump(results, open(f"{OUT}/results.json", "w"), indent=1)
print("home now:", sh("cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -1").strip())
