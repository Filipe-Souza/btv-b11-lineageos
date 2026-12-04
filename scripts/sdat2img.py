#!/usr/bin/env python3
"""Convert an Android block-OTA partition (X.transfer.list + X.new.dat) to a raw image.

Usage: sdat2img.py X.transfer.list X.new.dat OUT.img

Supports the full-image case used by LineageOS zips (transfer list v3/v4 with only `new`, `zero`
and `erase` commands). `new` ranges are filled from the data file in order; everything else is zero.
"""
import sys

BLOCK = 4096


def ranges(tok):
    n = [int(x) for x in tok.split(",")]
    assert n[0] == len(n) - 1 and n[0] % 2 == 0, tok
    return [(n[i], n[i + 1]) for i in range(1, len(n), 2)]


def main(tl, dat, out):
    lines = open(tl).read().split("\n")
    version = int(lines[0])
    cmds = lines[4:] if version >= 2 else lines[2:]
    top = 0
    with open(dat, "rb") as src, open(out, "wb") as dst:
        for line in cmds:
            if not line.strip():
                continue
            cmd, *args = line.split(" ")
            if cmd == "new":
                for a, b in ranges(args[0]):
                    dst.seek(a * BLOCK)
                    left = (b - a) * BLOCK
                    while left:
                        chunk = src.read(min(left, 16 << 20))
                        if not chunk:
                            sys.exit("sdat2img: data file ended early")
                        dst.write(chunk)
                        left -= len(chunk)
                    top = max(top, b)
            elif cmd in ("zero", "erase"):
                for a, b in ranges(args[0]):
                    top = max(top, b)
            else:
                sys.exit(f"sdat2img: unsupported command {cmd!r} (not a full image?)")
        if src.read(1):
            sys.exit("sdat2img: data left over after the last `new` command")
        dst.truncate(top * BLOCK)
    print(f"{out}: {top * BLOCK} bytes")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
