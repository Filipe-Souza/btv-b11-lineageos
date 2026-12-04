# LineageOS 22.2 (Android 15, Android TV) burn image for the BTV B11

`b11-lineage-22.2-20261203-shareable.img.xz` is a single Amlogic burn image for the **BTV B11**
TV box (Amlogic S905X3, 2 GB RAM, 16 GB eMMC, board ID `sm1_ac213_2g`, Wi-Fi/Bluetooth chip
BCM43430 rev 1 / AP6212A).

> **This image has not been burned to a box yet.** Every part in it is what runs on the reference
> box, and the file has been checked structurally (see "How it was checked"), but the one-pass burn
> itself is untested. Burning replaces the bootloader and erases the box's Android. There is no
> stock B11 firmware online that I could find: **back up your own box first** (the project's
> `scripts/backup-partitions.sh`), or accept that there is no way back.
>
> Only for the BTV B11. On another S905X3 box the RAM, storage and Ethernet settings will be wrong
> and it will most likely hang on the logo.

| File | SHA-256 |
|---|---|
| `b11-lineage-22.2-20261203-shareable.img.xz` (584 MB) | see `.img.xz.sha256` next to it |
| unpacked `.img` (2,130,948,416 bytes) | `ddad8b91c7dd2f5474f7911186f0cf0c049f15df1d734e0379266970378df2ac` |

## What is in it

- The unofficial **LineageOS 22.2 for X96 Air P2** build of 2026-06-11 by danielhuici / iFlashed,
  unmodified system, product, system_ext, odm and vendor_dlkm partitions rebuilt from that release.
- That ROM's bootloader (`U-Boot 2015.01-g2af7faa`), unmodified.
- A **B11 device tree** in place of the X96 Air one (2 GB RAM, HS200 eMMC, internal 100 Mb Ethernet),
  in the device-tree partition and inside the boot and recovery images.
- The ROM's vendor partition plus three files from the B11's stock firmware that make the radios
  work: `fw_bcm43438a1.bin`, `nvram_ap6212a.txt` (Wi-Fi) and `BCM43430A1.hcd` (Bluetooth). One
  duplicate firmware file for another chip (`fw_bcm4356a2_ag_p2p.bin`) was removed to make room.
- A request for the recovery to wipe data on first boot.

## What is not in it

- **No Google apps and no Play Store.** Add them yourself afterwards (below).
- **No root.** The boot image is unpatched. `adb root` is available through Developer options.
- No user data, accounts or apps, and no device keys or MAC addresses: those stay as they are on
  your box.

## Burning it

You need a USB A-to-A cable and the box's reset button (inside the AV jack on most units).

**Linux** (the project this file comes from has the tools and the watcher):

```bash
xz -dk b11-lineage-22.2-20261203-shareable.img.xz
sha256sum -c b11-lineage-22.2-20261203-shareable.img.sha256
scripts/setup-tools.sh
. scripts/env.sh && scripts/watch-usb.py     # start first, then power the box on with reset held
scripts/burn-image.sh b11-lineage-22.2-20261203-shareable.img
```

**Windows**: unpack the `.xz` (7-Zip), open the `.img` in Amlogic **USB Burning Tool**, leave
"Erase flash" at **Normal erase** (not "Erase all": that also removes the device keys), untick
"Erase bootloader" only if the tool refuses to start, press Start, then connect the box with reset
held. This route was not tried at all.

The first boot goes to the LineageOS recovery, which wipes data and restarts into the system. If
it stops at the recovery menu instead, choose **Factory reset** → **Format data/factory reset**,
then **Reboot system now**. Allow several minutes for the first start.

If the box stays on the logo for more than ten minutes, power-cycle it with reset held to get back
to USB mode (with the stock USB Burning Tool defaults that leads to the recovery instead; the Linux
script restores the USB-mode behaviour).

## After the first boot

- **Keyboard:** Back is **Win + Backspace** or **Win + Left**, Home is **Win + Enter**. Plain Esc
  does nothing. The first-run setup may sit on a Bluetooth "Searching for accessories" screen; try
  Back, or a mouse.
- **Network:** Ethernet works. Wi-Fi is 2.4 GHz only.
- **Debugging:** Settings → System → About → click the build number seven times, then Developer
  options → Network debugging (and Rooted debugging for `adb root`).
- **Google apps:** use the **Android TV** package `MindTheGapps-15.0.0-arm-ATV` (minimal), not the
  phone one linked in the ROM thread; the phone Play Store refuses to run on this build. Install it
  from the recovery (reset held at power-on, **Apply update** from an SD card or USB stick, accept
  the signature warning) right after burning, before setting the box up. Installing it over a
  system that has already been used was not tried.

## Known state on the reference box

Works: boot, HDMI video (720p tested) and audio, hardware H.264 decoding, Ethernet, internal
storage, USB keyboard and mouse, network ADB. Wi-Fi switches on and scans; Bluetooth switches on.
Not tested: joining a Wi-Fi network, Bluetooth pairing, the original remote, output above 720p,
DRM-protected streaming. Not working: ADB over the USB cable, in the system or the recovery.

## How it was checked

- Partitions rebuilt from the upstream ROM zip were compared with a box installed from that zip:
  the two partitions nothing ever touched (odm, vendor_dlkm) are byte-identical, and vendor differs
  only by the four files listed above.
- All six filesystems in the image pass `e2fsck`. No Google or Magisk packages are present, and the
  reference box's MAC addresses, IP address and account names do not occur in the image.
- The packed image was unpacked again and every member compared with its source.

## Credits and licences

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
  (`update`, `aml_image_v2_packer`, `flash-tool`) used to build and burn the image.
- [MindTheGapps](https://github.com/MindTheGapps): not included in the image; the Android TV variant
  [15.0.0-arm-ATV](https://github.com/MindTheGapps/15.0.0-arm-ATV) is the Google apps package to add afterwards.

LineageOS is released under Apache 2.0 and other open-source licences; the Amlogic kernel and
bootloader are GPL. The image also contains proprietary Amlogic and Broadcom firmware as shipped by
the ROM, plus the three Broadcom files named above from the B11's stock firmware. Sources for the
device tree change and all tooling are in the
[accompanying project](https://github.com/Filipe-Souza/btv-b11-lineageos).
