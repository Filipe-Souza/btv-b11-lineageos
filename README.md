# LineageOS 22.2 (Android 15) on the BTV B11 TV box

A port of the unofficial **LineageOS 22.2 for X96 Air P2** build to the **BTV B11** (Amlogic S905X3,
2 GB RAM). The upstream ROM does not boot on this box as shipped; this repository holds the device
tree changes, the build and flashing scripts, and a first-boot fix that make it boot.

Everything here was done on **one unit** on 2026-12-03. Treat it as a field report with tooling, not
a tested release.

> [!CAUTION]
> **Risk.** This replaces the bootloader and the partition layout. A wrong step leaves the box
> unbootable until it is restored over USB. There is **no stock firmware for the B11 online** that
> I could find, so your own backup is the only way back, and restoring it has **not been tested**.

## Download

A ready-to-burn image without Google apps and without root is attached to the
[releases](https://github.com/Filipe-Souza/btv-b11-lineageos/releases) of this repository. Read
[`docs/IMAGE-README.md`](docs/IMAGE-README.md) first: the image is for the BTV B11 only, it erases
the box, and **the one-pass burn has not been tested on a box yet**.

## Status

| Area | State | Notes |
|---|---|---|
| Boot, recovery, home screen | Works | LineageOS TV launcher; UI rendered at 1080p |
| RAM | Works | 1,985,644 kB reported after the device tree fix |
| Ethernet (internal 100 Mb PHY) | Works | after the device tree fix |
| Internal storage | Works | 11 GB `/data` |
| Network ADB | Works | via the fix package (key-authorised, port 5555) or Developer options → Network debugging |
| Wi-Fi (2.4 GHz) | Works after `scripts/install-b11-firmware.sh` | enables and scans (15 networks seen); joining a network not tested. Broken out of the box |
| Bluetooth | Turns on after `scripts/install-b11-firmware.sh` | adapter reaches ON; pairing not tested. Broken out of the box |
| First-run setup | **Hangs** with the phone Google package | LineageOS wizard sticks on "Searching for accessories"; skipped by the fix package. With the TV Google package the owner completed setup on the box without the fix package |
| Play Store | Works with the TV Google package | opens to the sign-in screen; sign-in and downloads not tested |
| USB keyboard | Works, with Android shortcuts | recovery: arrows/Enter. System: Back = Win+Backspace or Win+Left, Home = Win+Enter, Win+H or Alt+Esc. Plain Esc and Alt+Tab do nothing. Had no effect inside the setup wizard |
| USB device mode (ADB over the A-to-A cable) | **Broken** | in recovery and in the system; USB burning mode in u-boot works |
| HDMI audio | Works | confirmed by the owner during playback; PCM 48 kHz stereo |
| Hardware video decoding (H.264, HEVC) | Works | 4K HEVC and H.264 played with no dropped frames; see `docs/baseline-performance.md` |
| 4K output | Works | 2160p60 SDR on a Samsung TV; HDR not tested |
| HDMI-CEC | Works | a Samsung TV remote controls the box through Anynet+; the box adds no measurable delay |
| Stock IR remote, other codecs, DRM level | Not tested | |
| Root over ADB | Works | Settings → System → Developer options → **Rooted debugging**, then `adb root` |
| Root for apps (Magisk) | Installed by the owner | Magisk 31.1 active (`/debug_ramdisk/magisk`); the patched boot image keeps both copies of the B11 device tree |

## Performance baseline

Video played in Jellyfin for Android TV over Ethernet, with sound on HDMI. Two single runs on the
reference box, on two different screens; details in `docs/baseline-performance.md`.

| Metric | 720p display | 4K TV |
|---|---|---|
| Source video | 1918x802 H.264, 24 fps, about 2.7 Mbit/s | 3840x2160 HEVC, 24 fps, about 5.8 Mbit/s |
| Video decode | hardware (`OMX.amlogic.avc.decoder`, kernel `ammvdec_h264`) | hardware (`OMX.amlogic.hevc.decoder`, kernel `amvdec_h265`) |
| HDMI output | 720p60 (that display's limit) | 2160p60, 4:2:0 8-bit, SDR |
| Dropped frames / decode errors | 0 / 0 over 6,894 frames | 0 / 0; 724 frames in 30 s (24.1 fps) |
| Audio | software AAC to PCM 48 kHz stereo | same |
| CPU busy, all 4 cores (30 s) | 24% | 25% |
| CPU frequency (time-weighted, 1.908 GHz maximum) | about 1.19 GHz | about 1.27 GHz |
| GPU | 0% utilisation at 285 MHz | 0% utilisation at 285 MHz |
| SoC temperature | 48 to 50 C | 44.6 to 44.9 C |
| RAM available | about 412 MB of 1.98 GB | about 800 MB |

Resolution barely costs CPU because decoding is done in hardware; about one core's worth is busy in
both cases. The menus are rendered at 1080p and scaled; only the video plane is native 4K. The extra
free memory in the 4K run comes from limiting cached background processes to 2 on that day
(`device_config put activity_manager max_cached_processes 2`), not from the display. Memory is the
tight resource on this box, not CPU. HDR, Dolby Vision and high-bitrate 4K were not tested.

## Launcher benchmark

Five alternative Android TV launchers were installed on the reference box and measured against the
stock LineageOS TV launcher (2026-12-03, LineageOS 22.2, 720p display, default home screens, no
customisation). CPU is percent of one core; the box has four.

| Launcher | Source | Cold start | Memory (PSS) | Idle CPU | CPU while navigating | Frames while navigating |
|---|---|---|---|---|---|---|
| LineageOS TV launcher (stock) | part of the ROM | 0.58 s | 81 MB | 0.5% | 32% | median 21 ms, 90th pct 34 ms, 9.9% janky |
| [Arc Launcher](https://github.com/meddouribadis/arclauncher/) 1.3.0 | open source (GPL-3.0) | 0.75–1.0 s | 112 MB | 0.1% | 18% | not measurable |
| [FLauncher](https://github.com/osrosal/flauncher) 2025.07.001 | open source (GPL-3.0) | 0.65 s | 76 MB | 6% | 60% | not measurable |
| [Projectivy Launcher](https://github.com/spocky/miproja1) 4.74 | closed source, freemium | 1.0–1.1 s | 67 MB | 55% | 68% | median 27 ms, 90th pct 40 ms, 7.6% janky |
| [LeanbackOnFire](https://github.com/tsynik/LeanbackLauncher) 1.63 | source available | 1.2–1.3 s | 99 MB | 59% | 29% | median 34 ms, 90th pct 38 ms, 1.6% janky |
| [aLauncher](https://github.com/4v3ngR/aLauncher) 0.0.4 | open source (GPL-3.0), unmaintained | 1.3 s | 84 MB | 54% | 59% | not measurable |

What stands out:

- **Idle CPU separates them.** Projectivy, LeanbackOnFire and aLauncher keep drawing while nothing
  is happening (about 50 to 60 frames per second on the render thread for the first two), which
  holds roughly half a core busy for as long as the home screen is shown. Whether a setting stops
  this was not explored.
- **Arc Launcher** has no idle load and the lowest CPU while navigating, with the highest memory.
- **FLauncher** is the fastest alternative to start and the lightest in memory among those that idle properly.
- The stock launcher is the lightest overall but has no wallpaper or customisation.

How it was measured (`analysis/bench_launchers.py`, plus a second pass by hand):

- **Cold start:** `am start -S -W` three times (median), cross-checked with the system's
  `Displayed` log line. The two methods agree within about 0.25 s; a range is shown where they
  differ. The stock launcher can only be timed from the log line, because Android restarts the
  home app by itself.
- **Memory:** `TOTAL PSS` from `dumpsys meminfo <package>` after 48 s on the home screen.
- **Idle CPU:** process CPU time over 15 s after the same settle time.
- **Navigation:** 36 injected D-pad presses over about 13 s; CPU time of the launcher's processes
  and `dumpsys gfxinfo` frame statistics. Arc, FLauncher and aLauncher are Flutter apps that
  render outside Android's frame counter, so they have no frame statistics.

Limits: one box, one to three runs per figure, launchers installed side by side, default layouts.
Projectivy was measured after its welcome flow, with notification access not granted and usage
reporting declined. `nielsvanvelzen/tv-launcher` was left out because it has no released APK.

During the first attempt the box rebooted by itself while the script was flushing file caches
(`echo 3 > /proc/sys/vm/drop_caches`) between runs under memory pressure. No kernel log survived,
so the cause is unconfirmed; the script no longer does that, and two later passes of about
20 minutes in total completed without incident.

## Hardware

Read from the stock firmware over ADB and from the backup.

| | BTV B11 |
|---|---|
| SoC | Amlogic S905X3 (SM1), `ro.board.platform=franklin` |
| Board ID (device tree) | `sm1_ac213_2g` |
| RAM | 2 GB (`MemTotal` 2,055,116 kB on stock) |
| eMMC | 16 GB (`mmcblk0` 15,392,768 KiB), HS200 |
| Ethernet | internal 100 Mb PHY |
| Wi-Fi / Bluetooth | Broadcom SDIO, vendor `0x02d0` device `0xa9a6`, 2.4 GHz only |
| Stock firmware | Android 9, `PPR1.180610.011.20200807 test-keys`, kernel 4.9.113, 32-bit userspace |
| Stock bootloader | `U-Boot 2015.01-g420c551-dirty (Aug 07 2020)` |
| Stock quirks | network ADB on port **5188**, SELinux permissive, no `leanback` feature declared |

Stock partition sizes (KiB): `bootloader` 4096, `reserved` 65536, `cache` 1146880, `env` 8192,
`logo` 8192, `recovery` 24576, `misc` 8192, `dtbo` 8192, `cri_data` 8192, `param` 16384, `boot` 16384,
`rsv` 16384, `metadata` 16384, `vbmeta` 2048, `tee` 32768, `vendor` 393216, `odm` 65536,
`system` 1310720, `product` 131072, `data` 11929600.

## Upstream

Nothing from these projects is redistributed here; `scripts/fetch-upstream.sh` downloads and verifies them.

| File | SHA-256 |
|---|---|
| [`aml_install_package.img`](https://github.com/danielhuici/android_device_shenzhen_amedia_x96air_p2/releases/tag/v1) | `9edd058847a945837acf35e2b2505af52efe1350050778df1f63cfe84287fdcf` |
| `lineage-22.2-20260611-UNOFFICIAL-x96air_p2.zip` (same release) | `47a07b06dde5295a14366fc4d8befeb4b24ecd5dac97f671b28607caa436446f` |
| [`MindTheGapps-15.0.0-arm-ATV-minimal-20261128_212528.zip`](https://github.com/MindTheGapps/15.0.0-arm-ATV/releases) | `ce5a5728da92072e630688382d8be72b28eeb0eb8bc5bbfae58e57da474fa289` |

- **Use the Android TV Google package, not the one linked in the ROM thread.** The thread links the
  phone/tablet variant (`MindTheGapps/15.0.0-arm`). On this TV build its Play Store only shows "This
  version of the app isn't compatible with your device". The `-ATV` variant's Play Store opens normally.
- ROM thread: [[ROM][15][UNOFFICIAL][S905X3] LineageOS 22.2 for X96 Air](https://xdaforums.com/t/rom-15-unofficial-s905x3-lineageos-22-2-for-x96-air.4792319/) by iFlashed (status "Testing", tested only on the P2 variant with Broadcom Wi-Fi).
- Device tree: <https://github.com/danielhuici/android_device_shenzhen_amedia_x96air_p2> (`lineage-22.2`), kernel: <https://github.com/danielhuici/android_kernel_amlogic_linux-4.9>.
- The ROM runs kernel 4.9.337 (`armv8l`: 64-bit kernel, 32-bit userspace), build `lineage_x96air_p2-userdebug`.
- The ROM's bootloader is a custom build: `U-Boot 2015.01-g2af7faa-dirty (Jan 24 2025)`.

## What had to change

### 1. Device tree (the reason the upstream ROM hangs on the logo)

The ROM's device tree carries the same board ID as the B11 (`sm1_ac213_2g`) but describes different
hardware. `scripts/patch_dts.py` applies three changes, with values taken from the B11's stock tree:

| | Upstream (X96 Air P2) | B11 |
|---|---|---|
| `memory: linux,usable-memory` | `0xed800000` (about 3.8 GB) | `0x80000000` (2 GB) |
| `emmc: caps2` | `HS200`, `HS400` | `HS200` |
| `emmc: tx_delay` | `0x13` | `0x00` |
| `ethernet: pinctrl-names` | `external_eth_pins` | `internal_eth_pins`, `internal_gpio_pins` |
| `ethernet: mc_val` | `0x1621` | `0x4be04` |
| `ethernet: internal_phy` | `0` | `1` |
| `ethernet: rst_pin-gpios` | present | removed |

All three were applied together, so which of memory and eMMC caused the hang was not isolated.
The full diff is `dts/b11.patch`; the three trees are in `dts/`.

The device tree lives in **four places**, and all of them must carry the B11 version:
the `_aml_dtb` partition, and embedded in `boot.img` and `recovery.img` (twice each: the "second"
stage that Amlogic's u-boot reads, and the header-v2 dtb section). The ROM zip also ships
`boot.img` and `dtb.img` and would put the upstream tree back, so `scripts/build-b11.sh` replaces
both inside a copy of the zip. The replacement dtb is padded to the original 92,965 bytes so no
offsets change. The ROM's `vbmeta` has verification disabled (flags 3), so the modified images are accepted.

### 2. Bootloader

The ROM's own bootloader is used. It initialises RAM correctly on the B11; this was checked by
loading it into RAM over USB before writing it. Whether the **stock** bootloader could boot the
patched images was not tested: the one attempt with the stock bootloader was made before the
device tree was fixed.

The saved environment is the ROM bootloader's default with two deliberate differences (`flash-usb.sh env`):

- `run upgrade_key` is kept in `preboot`, so **reset held at power-on still offers USB burning
  mode** for about a second before falling through to recovery. The ROM default goes straight to recovery.
- `gpio set GPIOH_4; gpio set GPIOH_6` are left out. They are X96 Air board pins and I do not know
  what they drive on the B11. Wi-Fi and Bluetooth work without them (see section 4).

### 3. First-boot fix package (`fix-package/`)

LineageOS's setup wizard hangs on a Bluetooth accessory search, and there was no way in: the USB
keyboard did nothing, USB ADB does not work, and network ADB is off. The package is installed from
the recovery and adds three files to the **product** partition (the system partition has no free space):

- `etc/init/b11-adb.rc`: at boot completion, runs the script as root and keeps `adbd` running on TCP 5555.
- `etc/b11-fix.sh`: authorises the bundled ADB key, enables ADB, and once only marks setup complete,
  disables `org.lineageos.setupwizard`, and opens the home screen. Logs to `/data/local/tmp/b11-fix.log`.
- `etc/b11-adbkey.pub`: your ADB public key, added at build time.

It works because this is a userdebug build, where init may start a process in the `su` domain.
Network ADB stays on at every boot, limited to that key. To undo, delete the three files.
Google sign-in is skipped along with the wizard; add the account later in Settings.

### 4. Wi-Fi and Bluetooth firmware (`scripts/install-b11-firmware.sh`)

The B11's radio is a Broadcom BCM43430 rev 1 (AP6212A module, SDIO `02d0:a9a6`). The ROM's driver
identifies it correctly and then asks for files the ROM does not ship:

| | Wanted by the driver | In the ROM | Result |
|---|---|---|---|
| Wi-Fi firmware | `/vendor/firmware/wifi/fw_bcm43438a1.bin` | missing (only `...a0`) | `Open firmware file failed`, interface cannot come up |
| Wi-Fi config | `/vendor/firmware/wifi/nvram_ap6212a.txt` | missing | same |
| Bluetooth patch | `/vendor/etc/bluetooth/BCM43430A1.hcd` | missing | falls back to `BCM43430B0.hcd` (other chip revision); stack aborts with `Can't start stack ... HciHal` |

All three exist in the stock firmware (`/vendor/etc/wifi/6212/` and `/vendor/etc/bluetooth/BCM43438A1.hcd`),
so the script extracts them from your own `vendor.img` backup with `debugfs` and writes them into
the running system over a root ADB session. Firmware on the reference box: Wi-Fi `7.46.57.189`
(2016-11-25), NVRAM `AP6212A_NVRAM_V1.0.1_20160606`.

Details that cost time:

- The vendor partition has about 300 KB free, and ext4 additionally holds back 492 blocks, so
  writes fail with "No space left on device" and leave **0-byte files**. The script removes one
  redundant firmware copy (`fw_bcm4356a2_ag_p2p.bin`, identical to `fw_bcm4356a2_ag.bin`) and
  sets `/sys/fs/ext4/<dm>/reserved_clusters` to 0 for the session.
- `adb remount` is a trap here: it mounts a writable overlay backed by `/cache`, but the overlay
  is not re-applied at boot, so files written through it disappear after a reboot.
- `adb push` directly into `/vendor` is refused even as root; copy via `/data/local/tmp`.
- The Wi-Fi HAL rewrites the driver's `firmware_path` to `/vendor/firmware/wifi/` every time it
  starts, so the files have to live there; a different folder only works for manual tests.
- After failed attempts the Wi-Fi HAL process can be left unable to open its netlink socket
  ("Could not connect handle"); restart it (`stop/start vendor.wifi_hal_legacy`) or reboot.
- Android gives up for an hour after two failed Wi-Fi starts ("Already restarted wifi 2 times").
- The `GPIOH_4` / `GPIOH_6` settings left out of the bootloader environment were not needed.

## Layout

```
dts/           stock-b11.dts, x96air_p2-rom.dts, b11.dts, b11.patch
scripts/       env.sh, setup-tools.sh, fetch-upstream.sh, build-b11.sh, patch_dts.py, swap_dtb.py,
               watch-usb.py, backup-partitions.sh, flash-usb.sh, install-b11-firmware.sh,
               make-burn-image.sh, burn-image.sh, sdat2img.py, super_replace.py
fix-package/   recovery package sources and build.sh
analysis/      fdt_diff.py (dtb property diff), aml_bl33_extract.py (unpack u-boot's main stage),
               bench_launchers.py (the launcher benchmark)
docs/          IMAGE-README.md (the note that ships with the shareable burn image),
               usb-flash-session.log (every USB command sent to the reference box),
               baseline-performance.md (CPU, memory, temperature during video playback)
local/         git-ignored: tools, downloads, build output, and your private backup
```

## Reproducing it

Host: x86_64 Debian/Ubuntu with `git`, `curl`, `python3`, `zip`, `unzip`, `adb`. You also need a USB
A-to-A cable, a USB keyboard, a microSD card or USB stick (FAT32), and wired Ethernet.

### Build (no device needed)

```bash
scripts/setup-tools.sh       # Khadas `update` tool, libusb-0.1, dtc into local/tools (no root)
scripts/fetch-upstream.sh    # downloads + checksums into local/upstream
scripts/build-b11.sh         # images and the B11 ROM zip into local/out
fix-package/build.sh         # local/out/b11-fix.zip with YOUR adb key
```

`build-b11.sh` reproduces, byte for byte, the device tree and images that were flashed to the reference box:

| Output | SHA-256 |
|---|---|
| `b11.dtb` | `35fe4997452cd573d566950bb9879f56980b3cc324710bbb7b6fcbd654f33056` |
| `boot-install.img` | `c92ef1906f64f7d94b79ce1b7dfd121739f796dc02b240b755937bf66c1d03c2` |
| `recovery.img` | `4696d050c4a81149ce1a6e384ec849d7715081c71bd371fe78a1e32f63efae41` |
| `u-boot.bin` (unmodified upstream) | `55ffda11ace1fb684eed4fb42fc11af83c3595d5caa08c6539c70520217ee508` |

The zip's hash varies with timestamps; its `boot.img` and `dtb.img` members are what matter.

### Enter USB burning mode

```bash
. scripts/env.sh
scripts/watch-usb.py         # start this first
```

Then unplug the box, hold the reset button, plug power in and keep holding about 10 seconds. The
bootloader only waits about a second for a host tool, which is why the watcher has to be running
already. `identify` should answer `0-7-0-16-0-0-0`. Things that did **not** work on stock:
`reboot update` over ADB (lands in the stock recovery), and waiting to run the tool by hand.

### Back up first

```bash
scripts/backup-partitions.sh               # firmware partitions + device tree, about 2 GB
scripts/backup-partitions.sh cache data    # optional, +13 GB, about 25 minutes
```

`reserved` (device keys, MAC addresses) cannot be read this way. The flashing steps below use
`disk_initial 0`, which does not erase it. The dumps contain your accounts; never publish them.

### Flash over USB

Run one step at a time and read the output. `scripts/flash-usb.sh` is a transcription of the
commands in `docs/usb-flash-session.log`; **the script itself has not been run end to end**, and
on the reference box the layout step was first done with the upstream device tree and repeated
with the patched one.

```bash
scripts/flash-usb.sh layout       # B11 device tree, partition layout, boot/recovery/logo/super/vbmeta/misc
scripts/flash-usb.sh to-bootrom   # erase eMMC bootloader, reset: identify now answers 3-2-0-0-0-0-0
scripts/flash-usb.sh ram-boot     # ROM bootloader into RAM only: must end at 0-7-0-16-0-0-0
scripts/flash-usb.sh bootloader   # write it to eMMC, read back
scripts/flash-usb.sh env          # bootloader settings (see "Bootloader" above)
scripts/flash-usb.sh reset
```

If `ram-boot` does not come up, stop: load your backed-up `bootloader.img` the same way and write
it back (see the comment at the top of the script). That path was never exercised.

The box should now start the **LineageOS recovery** (give it a minute on the logo).

### Install from the recovery

Copy to the card: `local/out/lineage-22.2-20260611-UNOFFICIAL-b11.zip`, the MindTheGapps zip, and
`local/out/b11-fix.zip`. With the USB keyboard:

1. **Factory reset** → **Format data/factory reset**.
2. **Apply update** → the card → the B11 ROM zip. Answer **Yes** to "signature verification
   failed" (the zip was modified). Do not use the upstream zip.
3. **Advanced** → **Reboot to recovery**. Without it the Google package once failed with "your
   system is Android (SDK )". Do not use **Format system** after installing the ROM.
4. **Apply update** → MindTheGapps (the `-ATV` zip), then, if you want it, `b11-fix.zip`
   (expect `product: 3 of 3 files`).
5. **Reboot system now**, Ethernet connected. With the fix package, about a minute after boot the
   home screen replaces the setup screen and `adb connect <box ip>:5555` works from the computer
   whose key you built in. Reinstalling the ROM zip removes the fix package; install it again after.

"Apply from ADB" (sideload) does not work: the box never appears on USB in recovery.

### After first boot: Wi-Fi and Bluetooth

On the box: Settings → System → About → click the build number seven times, then Developer
options → **Network debugging** and **Rooted debugging**. On the host:

```bash
scripts/install-b11-firmware.sh <box ip>
adb -s <box ip>:5555 reboot
```

This step needs your stock `vendor.img` backup. Reinstalling the ROM zip undoes it.

## One-pass burn image

Once a box is set up the way you want its system partitions, `scripts/make-burn-image.sh` turns it
into a single Amlogic burn image (about 2.0 GB) that carries everything in one file: the ROM's
bootloader, the B11 device tree, boot, recovery, logo, dtbo, vbmeta, and the whole 2 GB `super`
area copied from the box (system, vendor with the Wi-Fi/Bluetooth firmware, product and system_ext
with the Google apps).

```bash
scripts/make-burn-image.sh <box ip>              # boot image as on the box (stays Magisk-patched if it is)
scripts/make-burn-image.sh <box ip> --unrooted   # unpatched B11 boot image instead
scripts/make-burn-image.sh <box ip> --shareable  # no Google apps, no root: the one to give to others
scripts/burn-image.sh local/burn-image/b11-lineage-22.2-<date>.img
```

- It needs a root ADB session and read-only system partitions (reboot first if you used `adb remount`).
  Every partition copy is checked against a checksum computed on the box, and the finished image
  is unpacked again and compared member by member.
- **Not included:** `/data` (installed apps, accounts, settings), the bootloader environment, and
  the `reserved` area with the device keys and MAC addresses. The image's `misc` partition asks the
  recovery to wipe data on first boot.
- **Untested as a whole:** the images built on the reference box have been verified structurally
  but **have not been burned to a box**. `burn-image.sh` drives Khadas' `flash-tool`, whose exact
  sequence was never run on a B11; the same steps were only done by hand. It deliberately does not
  pass `--wipe`, to keep the `disk_initial 0` behaviour that preserved the device keys.
- The default and `--unrooted` images contain Google's apps. They are for your own boxes, are
  git-ignored, and should not be published.
- `--shareable` replaces system, product and system_ext with the untouched partitions rebuilt from
  the upstream ROM zip (`scripts/sdat2img.py`, `scripts/super_replace.py`) and uses the unpatched
  boot image, so the result has no Google apps and no root. vendor still comes from the box, with
  the three B11 firmware files. `docs/IMAGE-README.md` is the note to ship with it: contents,
  burning steps for Linux and Windows, how to add the TV Google package, and how it was checked.
  It still carries the ROM's proprietary Amlogic and Broadcom firmware plus the three Broadcom
  files from the B11's stock firmware; whether to publish those is your call.

The reference box had Magisk 31.1 installed by its owner (boot image patched) when its image was
taken, which is why there are two variants.

## Things learned along the way

- `update identify` exits non-zero even on success; do not chain on it.
- `update bulkcmd` silently truncates commands at about 64 characters. Long u-boot variables have
  to be built from short pieces.
- `update mread store <part> normal <size> <file>` handles a 12 GB read in one pass.
- A dumped `bootloader` partition has the same format as the `u-boot.bin` in an install package
  (`@AML` at offset 0x10), which is what makes loading a backup into RAM plausible.
- The stock environment has a typo in `recovery_from_flash` (`recovery_part={recovery_part}`, missing `$`).
- The stock device tree is for a 32-bit kernel (`#address-cells = <1>`), the ROM's for a 64-bit
  kernel (`<2>`), so stock values cannot be pasted across without adjusting cell counts.
- LineageOS "Network debugging" did not survive a reboot until `persist.adb.tcp.port` was set to
  5555 from a root shell.
- Claro tv+ (Android TV) 2.06.02 needs API 32; that was the original reason for leaving Android 9.
  Not re-tested on LineageOS.

## Open items

- Wi-Fi: join a network and measure throughput. Bluetooth: pair a device.
- Package the firmware step for the recovery, so it does not need a root ADB session.
- Burn the one-pass image to a box and confirm it boots.
- USB device mode (`dwc2_a` is `controller-type = <3>` (OTG) in the ROM tree, `disabled` on stock).
- Test restoring the stock backup.
- Stock IR remote, HDR and Dolby Vision, high-bitrate 4K, Widevine level.

## Credits

- [LineageOS](https://lineageos.org/) ([source](https://github.com/LineageOS)): the operating system this port runs.
- [danielhuici](https://github.com/danielhuici), posting on XDA as [iFlashed](https://xdaforums.com/m/iflashed.6487599/): the
  [LineageOS 22.2 for X96 Air P2](https://xdaforums.com/t/rom-15-unofficial-s905x3-lineageos-22-2-for-x96-air.4792319/)
  build this port is made from, with its
  [device tree](https://github.com/danielhuici/android_device_shenzhen_amedia_x96air_p2) and
  [kernel](https://github.com/danielhuici/android_kernel_amlogic_linux-4.9).
- [MrArtemSid](https://github.com/MrArtemSid): the
  [H96 Max X3 device tree](https://github.com/MrArtemSid/android_device_haochuangyi_h96_max_x3) and kernel that the
  X96 Air P2 build credits as its base.
- [TheMuppets](https://github.com/TheMuppets): the Amlogic vendor blobs
  ([proprietary_vendor_amlogic](https://github.com/TheMuppets/proprietary_vendor_amlogic)) credited by the X96 Air P2 build.
- Amlogic / droidlogic: the kernel, bootloader and hardware support code underneath all of the above.
- [Khadas](https://github.com/khadas): the Linux Amlogic USB tools in [khadas/utils](https://github.com/khadas/utils)
  (`update`, `aml_image_v2_packer`, `flash-tool`) used by every USB script here.
- [MindTheGapps](https://github.com/MindTheGapps): the Google apps packages; the Android TV variant
  [15.0.0-arm-ATV](https://github.com/MindTheGapps/15.0.0-arm-ATV) is the one that works on this build.
