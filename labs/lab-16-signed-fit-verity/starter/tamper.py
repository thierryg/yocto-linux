#!/usr/bin/env python3
"""Lab 16: modify one byte in a copy of the disk image.

usage: tamper.py fit|rootfs <source.wic> <copy.wic>
"""

import mmap
import shutil
import struct
import sys

SECTOR = 512
FDT_MAGIC = b"\xd0\x0d\xfe\xed"
GREETING = b"Hello, %s!\n"


def partitions(disk):
    """Return {name: (start, end)} in bytes, read from the GPT."""
    header = disk[SECTOR : 2 * SECTOR]
    if header[:8] != b"EFI PART":
        sys.exit("FAIL: no GPT in this image")
    table, count, size = struct.unpack_from("<QII", header, 72)
    found = {}
    for index in range(count):
        offset = table * SECTOR + index * size
        entry = disk[offset : offset + size]
        first, last = struct.unpack_from("<QQ", entry, 32)
        if first:
            name = entry[56:128].decode("utf-16-le").rstrip("\0")
            found[name] = (first * SECTOR, (last + 1) * SECTOR)
    return found


def main():
    if len(sys.argv) != 4 or sys.argv[1] not in ("fit", "rootfs"):
        sys.exit(__doc__)
    target, source, copy = sys.argv[1:]
    shutil.copyfile(source, copy)
    with open(copy, "r+b") as f, mmap.mmap(f.fileno(), 0) as disk:
        start, end = partitions(disk)["boot" if target == "fit" else "rootfs"]
        if target == "fit":
            # A byte in the middle of the compressed kernel
            offset = disk.find(FDT_MAGIC, start, end)
            position = offset + 4 * 1024 * 1024
        else:
            # The text printed by training-hello, in libgreeting.so.1
            offset = position = disk.find(GREETING, start, end)
        if offset < 0:
            sys.exit(f"FAIL: nothing to modify in the {target} partition")
        disk[position] ^= 0x01
        print(f"Changed one byte at offset {position} of {copy} ({target})")


if __name__ == "__main__":
    main()
