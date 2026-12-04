#!/usr/bin/env python3
"""Extract the LZ4-compressed main stage (BL33, u-boot proper) from an Amlogic u-boot.bin.

Usage: aml_bl33_extract.py U-BOOT.bin OUT.bin
Then:  strings -n 8 OUT.bin | grep -E '^U-Boot 20|^preboot=|^bootcmd='

Works on a bootloader partition dump as well as on the DDR.USB / u-boot.bin from an install
package. Finds the 'LZ4C' marker, skips the 128-byte header and decodes one LZ4 block with a
small pure-Python decoder. Used to compare the built-in environment of two bootloaders.
"""
import sys


def lz4_block(src, maxout=8<<20):
    out=bytearray(); i=0; n=len(src)
    try:
        while i<n and len(out)<maxout:
            t=src[i]; i+=1
            l=t>>4
            if l==15:
                while True:
                    b=src[i]; i+=1; l+=b
                    if b!=255: break
            out+=src[i:i+l]; i+=l
            if i>=n: break
            off=src[i]|(src[i+1]<<8); i+=2
            if off==0 or off>len(out): break
            m=(t&15)
            if m==15:
                while True:
                    b=src[i]; i+=1; m+=b
                    if b!=255: break
            m+=4
            s=len(out)-off
            for k in range(m): out.append(out[s+k])
    except IndexError: pass
    return bytes(out)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    d = open(sys.argv[1], 'rb').read()
    pos = d.find(b'LZ4C')
    if pos < 0:
        sys.exit('no LZ4C marker found')
    out = lz4_block(d[pos + 128:pos + 128 + 900000])
    if b'U-Boot 20' not in out:
        sys.exit('decoded data does not look like u-boot')
    open(sys.argv[2], 'wb').write(out)
    print(f'{sys.argv[2]}: {len(out)} bytes')
