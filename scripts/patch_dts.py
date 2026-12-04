#!/usr/bin/env python3
"""Turn the decompiled X96 Air P2 device tree into the BTV B11 variant.

Usage: patch_dts.py IN.dts OUT.dts

Three hardware differences are corrected, with the B11 values taken from the box's stock device tree:
  1. RAM: the ROM tree declares ~3.8 GB usable memory; the B11 has 2 GB.
  2. eMMC: the ROM tree enables HS400 with tx_delay 0x13; the B11 stock tree uses HS200 only, tx_delay 0.
  3. Ethernet: the ROM tree uses an external (RGMII) PHY; the B11 uses the SoC's internal 100 Mb PHY.

Every replacement must match exactly once, so a different upstream tree fails loudly instead of
being half-patched.
"""
import re
import sys


def main(src, dst):
    s = open(src).read()

    def sub(old, new):
        nonlocal s
        if s.count(old) != 1:
            sys.exit(f"patch_dts: expected exactly one match, found {s.count(old)}:\n{old}")
        s = s.replace(old, new)

    def phandle(node):
        m = re.search(node + r" \{.*?phandle = <(0x[0-9a-f]+)>;", s, re.S)
        if not m:
            sys.exit(f"patch_dts: no phandle for {node}")
        return m.group(1)

    # 1. memory: 2 GB
    sub("linux,usable-memory = <0x00 0x00 0x00 0xed800000>;",
        "linux,usable-memory = <0x00 0x00 0x00 0x80000000>;")

    # 2. eMMC: HS200 only, stock tx_delay
    sub('caps2 = "MMC_CAP2_HS200", "MMC_CAP2_HS400";', 'caps2 = "MMC_CAP2_HS200";')
    sub("tx_delay = <0x13>;", "tx_delay = <0x00>;")

    # 3. Ethernet: internal PHY (pin groups already exist in the ROM tree, only unused)
    eth, gpio = phandle("internal_eth_pins"), phandle("internal_gpio_pins")
    ext = phandle("external_eth_pins")
    block = re.search(
        r'\t\tpinctrl-names = "external_eth_pins";\n'
        r"\t\tpinctrl-0 = <" + ext + r">;\n"
        r"\t\tmc_val = <0x1621>;\n"
        r"\t\tinternal_phy = <0x00>;\n"
        r"\t\trst_pin-gpios = <[^>]+>;\n", s)
    if not block:
        sys.exit("patch_dts: ethernet block not found")
    sub(block.group(0),
        '\t\tpinctrl-names = "internal_eth_pins", "internal_gpio_pins";\n'
        f"\t\tpinctrl-0 = <{eth}>;\n"
        f"\t\tpinctrl-1 = <{gpio}>;\n"
        "\t\tmc_val = <0x4be04>;\n"
        "\t\tinternal_phy = <0x01>;\n")

    open(dst, "w").write(s)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
