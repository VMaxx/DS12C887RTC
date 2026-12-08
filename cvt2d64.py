#!/usr/bin/env python3
"""Add a sequential GEOS .cvt file to a .d64 disk image.

Usage: python cvt2d64.py FILE.cvt DISK.d64

The disk image is modified in place (a .bak copy is written first).
Only GEOS SEQUENTIAL files (like ds12c887rtc.cvt) are supported, and only
35-track images (174848 bytes, or 175531 with error info).
"""

import shutil
import sys

SECTORS = [21] * 17 + [19] * 7 + [18] * 6 + [17] * 5  # tracks 1-35
DIR_TRACK = 18


def offset(t, s):
    return (sum(SECTORS[: t - 1]) + s) * 256


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    cvt_name, d64_name = sys.argv[1], sys.argv[2]

    cvt = open(cvt_name, "rb").read()
    entry, sig = cvt[:30], cvt[30:254]
    if b"formatted GEOS file" not in sig:
        sys.exit("%s: not a GEOS Convert (.cvt) file" % cvt_name)
    if entry[21] != 0:
        sys.exit("%s: VLIR files are not supported" % cvt_name)
    header = cvt[254:508]
    data = cvt[508:]
    if len(header) != 254 or not data:
        sys.exit("%s: file is truncated" % cvt_name)

    img = bytearray(open(d64_name, "rb").read())
    if len(img) not in (174848, 175531):
        sys.exit("%s: only 35-track .d64 images are supported" % d64_name)

    bam = offset(DIR_TRACK, 0)
    if img[bam + 0xAD : bam + 0xBD] != b"GEOS format V1.0":
        print("note: %s is not GEOS-formatted; deskTop will offer to convert "
              "it when opened" % d64_name)

    name = bytes(entry[3:19])

    # Find a free directory slot (and check the name isn't taken)
    slot = None
    t, s = img[bam], img[bam + 1]
    seen = set()
    while t and (t, s) not in seen:
        seen.add((t, s))
        base = offset(t, s)
        for i in range(8):
            e = base + i * 32
            ftype = img[e + 2]
            if ftype and bytes(img[e + 5 : e + 21]) == name:
                sys.exit("%s: a file with this name already exists" % d64_name)
            if ftype == 0 and slot is None:
                slot = e
        t, s = img[base], img[base + 1]
    if slot is None:
        sys.exit("%s: directory is full" % d64_name)

    # Sector allocation via the BAM
    def is_free(t, s):
        return img[bam + 4 * t + 1 + s // 8] & (1 << (s % 8))

    def allocate():
        for t in list(range(17, 0, -1)) + list(range(19, 36)):
            for s in range(SECTORS[t - 1]):
                if is_free(t, s):
                    img[bam + 4 * t + 1 + s // 8] &= ~(1 << (s % 8)) & 0xFF
                    img[bam + 4 * t] -= 1
                    return t, s
        sys.exit("%s: disk full" % d64_name)

    chunks = [data[i : i + 254] for i in range(0, len(data), 254)]
    hdr_ts = allocate()
    data_ts = [allocate() for _ in chunks]

    o = offset(*hdr_ts)
    img[o : o + 256] = b"\x00\xff" + header

    for i, chunk in enumerate(chunks):
        o = offset(*data_ts[i])
        if i + 1 < len(chunks):
            link = bytes(data_ts[i + 1])
        else:
            link = bytes([0, len(chunk) + 1])
        img[o : o + 256] = (link + chunk).ljust(256, b"\x00")

    e = bytearray(entry)
    e[0] = entry[0] | 0x80
    e[1:3] = bytes(data_ts[0])
    e[19:21] = bytes(hdr_ts)
    blocks = len(chunks) + 1
    e[28:30] = bytes([blocks & 0xFF, blocks >> 8])
    img[slot + 2 : slot + 32] = e

    shutil.copyfile(d64_name, d64_name + ".bak")
    open(d64_name, "wb").write(img)
    print("added %s (%d blocks) to %s, header at %d/%d"
          % (name.rstrip(b"\xa0").decode("latin-1"), blocks, d64_name, *hdr_ts))


if __name__ == "__main__":
    main()
