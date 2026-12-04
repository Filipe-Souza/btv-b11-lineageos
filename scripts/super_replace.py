#!/usr/bin/env python3
"""Inspect an Android dynamic-partition (super) image, or replace partitions inside it in place.

Usage: super_replace.py SUPER.img                      list partitions and their extents
       super_replace.py SUPER.img NAME=FILE [...]      overwrite partition NAME with FILE

The logical-partition metadata is read from the image and left untouched, so a replacement must be
exactly the size of the partition it replaces and the partition must be one linear extent. That is
the case for images rebuilt from the same ROM zip the box was installed from.
"""
import struct
import sys

SECTOR = 512
GEOMETRY_OFFSET = 4096
METADATA_OFFSET = 4096 * 3


def read_table(path):
    with open(path, "rb") as f:
        f.seek(GEOMETRY_OFFSET)
        magic, = struct.unpack("<I", f.read(4))
        if magic != 0x616C4467:
            sys.exit("not a super image (geometry magic missing)")
        f.seek(METADATA_OFFSET)
        head = f.read(128)
        magic, major, minor, header_size = struct.unpack_from("<IHHI", head, 0)
        if magic != 0x414C5030:
            sys.exit("metadata header magic missing")
        tables_size, = struct.unpack_from("<I", head, 44)
        p_off, p_num, p_size, e_off, e_num, e_size = struct.unpack_from("<6I", head, 80)
        f.seek(METADATA_OFFSET + header_size)
        tables = f.read(tables_size)
    extents = [struct.unpack_from("<QIQI", tables, e_off + i * e_size) for i in range(e_num)]
    parts = {}
    for i in range(p_num):
        raw = tables[p_off + i * p_size: p_off + (i + 1) * p_size]
        name = raw[:36].split(b"\0")[0].decode()
        _attrs, first, num, _group = struct.unpack_from("<4I", raw, 36)
        parts[name] = extents[first:first + num]
    return parts


def main(argv):
    if len(argv) < 2:
        sys.exit(__doc__)
    path = argv[1]
    parts = read_table(path)
    if len(argv) == 2:
        for name, ext in parts.items():
            for sectors, ttype, start, _src in ext:
                print(f"{name:12} start sector {start:8}  {sectors * SECTOR:10} bytes  type {ttype}")
        return
    with open(path, "r+b") as out:
        for spec in argv[2:]:
            name, _, src = spec.partition("=")
            ext = parts.get(name)
            if not ext or len(ext) != 1 or ext[0][1] != 0:
                sys.exit(f"{name}: not present as a single linear extent")
            sectors, _t, start, _s = ext[0]
            data_len = 0
            with open(src, "rb") as f:
                f.seek(0, 2)
                data_len = f.tell()
                if data_len != sectors * SECTOR:
                    sys.exit(f"{name}: {src} is {data_len} bytes, partition is {sectors * SECTOR}")
                f.seek(0)
                out.seek(start * SECTOR)
                while True:
                    chunk = f.read(16 << 20)
                    if not chunk:
                        break
                    out.write(chunk)
            print(f"{name}: replaced with {src} ({data_len} bytes at sector {start})")


if __name__ == "__main__":
    main(sys.argv)
