#!/usr/bin/env python3
"""Diff two flattened device trees property by property (no dtc needed).

Usage: fdt_diff.py A.dtb B.dtb [substring ...]
Prints every property whose value differs, optionally limited to paths containing a substring
(for example: memory ethernet emmc dwc2). phandle properties are skipped because they are
renumbered between builds.
"""
import struct,sys
def parse(p):
    d=open(p,'rb').read()
    magic,total,off_struct,off_str=struct.unpack_from('>IIII',d,0)
    assert magic==0xd00dfeed
    i=off_struct; path=[]; out={}
    while True:
        tok=struct.unpack_from('>I',d,i)[0]; i+=4
        if tok==1:
            e=d.index(b'\0',i); name=d[i:e].decode(); i=(e+4)&~3; path.append(name)
        elif tok==2: path.pop()
        elif tok==3:
            ln,no=struct.unpack_from('>II',d,i); i+=8; val=d[i:i+ln]; i=(i+ln+3)&~3
            e=d.index(b'\0',off_str+no); out['/'.join(path)+':'+d[off_str+no:e].decode()]=val
        elif tok==4: continue
        elif tok==9: break
    return out
def show(v):
    if v and v[-1:]==b'\0' and all(32<=c<127 or c==0 for c in v) : return repr(v[:-1].replace(b'\0',b'|').decode())
    if len(v)%4==0 and len(v)<=32: return ' '.join('%x'%x for x in struct.unpack('>%dI'%(len(v)//4),v))
    return '<%d bytes>'%len(v)
if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    a = parse(sys.argv[1]); b = parse(sys.argv[2]); pat = sys.argv[3:]
    for k in sorted(set(a) | set(b)):
        if pat and not any(x in k for x in pat):
            continue
        if a.get(k) != b.get(k) and 'phandle' not in k:
            print(k, '\n   A =', show(a[k]) if k in a else None, '\n   B =', show(b[k]) if k in b else None)
