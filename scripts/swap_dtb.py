#!/usr/bin/env python3
"""Replace every embedded copy of one device tree blob with another of the same size.

Usage: swap_dtb.py OLD.dtb NEW.dtb IN.img OUT.img

The ROM's boot and recovery images (Android boot header v2) each carry the device tree twice: once
as the "second" stage, which Amlogic's u-boot uses, and once in the v2 dtb section. Both copies are
replaced in place; nothing else in the image changes, so sizes and offsets stay valid. The header's
SHA-1 id and the AVB hash footer no longer match, which is accepted because the ROM's vbmeta has
verification disabled (flags = 3).
"""
import sys


def main(old_p, new_p, in_p, out_p):
    old, new = open(old_p, "rb").read(), open(new_p, "rb").read()
    if len(old) != len(new):
        sys.exit(f"swap_dtb: sizes differ ({len(old)} vs {len(new)}); pad the new dtb with dtc -S {len(old)}")
    img = open(in_p, "rb").read()
    n = img.count(old)
    if n == 0:
        sys.exit(f"swap_dtb: {in_p} does not contain {old_p}")
    out = img.replace(old, new)
    assert len(out) == len(img) and out.count(new) >= n
    open(out_p, "wb").write(out)
    print(f"{out_p}: replaced {n} device tree cop{'y' if n == 1 else 'ies'}")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(*sys.argv[1:])
