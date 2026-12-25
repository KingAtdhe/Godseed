#!/usr/bin/env python3
"""Do the native libraries of an APK, AAB or AAR work on phones with 16 KB memory pages? Google Play refuses an app that does not.
tools/check_pages.py build/godseed.apk        ends with 1 and names the library when one does not

Two things count for the 64-bit libraries (32-bit phones have no 16 KB pages): every LOAD part of the library is aligned to
16 KB (how it was linked), and a library stored unpacked in an APK starts at a multiple of 16 KB (how it was zipped)."""
import struct, sys, zipfile

PAGE = 16384
z = zipfile.ZipFile(sys.argv[1])
bad = n = 0
for i in z.infolist():
    if not i.filename.endswith(".so"):
        continue
    d = z.read(i)
    if d[:4] != b"\x7fELF":
        print("BAD  %s: not a library" % i.filename); bad += 1; continue
    if d[4] != 2:
        print("  -  %s: 32 bit, not concerned" % i.filename); continue
    n += 1
    off, = struct.unpack_from("<Q", d, 32)
    size, count = struct.unpack_from("<HH", d, 54)
    align = [struct.unpack_from("<Q", d, off + k * size + 48)[0] for k in range(count)
             if struct.unpack_from("<I", d, off + k * size)[0] == 1]
    why = "" if align and min(align) >= PAGE else "LOAD parts aligned to %s" % min(align, default=0)
    how = "packed"
    if i.compress_type == zipfile.ZIP_STORED:
        z.fp.seek(i.header_offset + 26)
        a, b = struct.unpack("<HH", z.fp.read(4))
        at = i.header_offset + 30 + a + b
        how = "stored at %d" % at
        if at % PAGE and sys.argv[1].endswith(".apk"):
            why += (", " if why else "") + "stored at %d, not a multiple of 16 KB" % at
    print("%s  %s: LOAD %s, %s" % ("BAD" if why else "ok ", i.filename, min(align, default=0), why or how))
    bad += bool(why)
print("%d libraries of 64 bit, %d bad" % (n, bad))
sys.exit(1 if bad or not n else 0)
