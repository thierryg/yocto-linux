#!/bin/sh
# Lab 9: check the partition table of the A/B disk image.
# Run it in the build directory, with the build environment loaded:
#   verify.sh [image name]        (default: acme-image)
# Only the start of the disk is read, so the check takes a second.
set -eu

[ -n "${BUILDDIR:-}" ] || { echo "FAIL: load the build environment first"; exit 1; }
image=${1:-acme-image}
cd "$BUILDDIR"
deploy=$(bitbake-getvar --value DEPLOY_DIR_IMAGE | tail -n 1)
machine=$(bitbake-getvar --value MACHINE | tail -n 1)
disk=$deploy/$image-$machine.rootfs.wic.zst
bmap=$deploy/$image-$machine.rootfs.wic.bmap

[ -f "$disk" ] || { echo "FAIL: $disk does not exist"; exit 1; }
status=0
if [ -f "$bmap" ]; then
    echo "PASS: the block map exists"
else
    echo "FAIL: $bmap does not exist"
    status=1
fi

table=$(mktemp)
trap 'rm -f "$table"' EXIT
# The primary GPT is in the first 34 sectors.
zstd -dc < "$disk" 2>/dev/null | head -c 17408 > "$table"

python3 - "$table" <<'END' || status=1
import struct
import sys

data = open(sys.argv[1], "rb").read()
failed = False


def check(ok, text):
    global failed
    print("%s: %s" % ("PASS" if ok else "FAIL", text))
    failed = failed or not ok


if data[512:520] != b"EFI PART":
    print("FAIL: the disk has no GPT")
    sys.exit(1)

entries, count, size = struct.unpack_from("<QII", data, 512 + 72)
parts = []
for i in range(count):
    entry = data[entries * 512 + i * size:][:128]
    if len(entry) == 128 and entry[:16] != bytes(16):
        first, last = struct.unpack_from("<QQ", entry, 32)
        name = entry[56:128].decode("utf-16-le").rstrip("\0")
        parts.append((name, first * 512, (last - first + 1) * 512))

MIB = 1024 * 1024
for name, start, length in parts:
    print("      %-10s start %5.0f MiB  size %5.0f MiB" % (name, start / MIB, length / MIB))

names = [p[0] for p in parts]
check(names == ["boot", "rootfs_a", "rootfs_b", "data"],
      "the partitions are boot, rootfs_a, rootfs_b, data, in this order")
check(all(p[1] % (4 * MIB) == 0 for p in parts),
      "every partition starts on a 4 MiB boundary")
sizes = {p[0]: p[2] for p in parts}
slot = sizes.get("rootfs_a")
check(slot is not None and slot == sizes.get("rootfs_b"),
      "both slots have the same size")
check(slot == 512 * MIB, "a slot has 512 MiB")
sys.exit(1 if failed else 0)
END

exit $status
