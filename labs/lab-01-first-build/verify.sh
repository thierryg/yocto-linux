#!/bin/sh
# Lab 1: check the image files, then boot the image in QEMU up to the login prompt.
# Run it in the build directory, with the build environment loaded.
set -eu

image=${1:-core-image-minimal}
limit=${LAB_BOOT_TIMEOUT:-600}

command -v bitbake-getvar >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

machine=$(bitbake-getvar --value MACHINE | tail -n 1)
deploy=$(bitbake-getvar --value DEPLOY_DIR_IMAGE | tail -n 1)

if [ "$machine" != "qemuarm64" ]; then
    echo "FAIL: MACHINE is '$machine', expected 'qemuarm64'"
    exit 1
fi
echo "PASS: MACHINE is qemuarm64"

# QEMU machines deploy a compressed image by default.
fstype=ext4
[ -e "$deploy/$image-$machine.rootfs.ext4" ] || fstype=ext4.zst

for file in Image "$image-$machine.rootfs.$fstype" "$image-$machine.rootfs.qemuboot.conf"; do
    if [ ! -e "$deploy/$file" ]; then
        echo "FAIL: $deploy/$file is missing"
        exit 1
    fi
    echo "PASS: $file is deployed"
done

log=$(mktemp)
# "snapshot" keeps the image file unchanged. The machine name is not given: it conflicts
# with the machine/ fragment of a build directory created by bitbake-setup.
runqemu "$image" "$fstype" nographic slirp snapshot >"$log" 2>&1 </dev/null &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; rm -f "$log"' EXIT

elapsed=0
while ! grep -q "$machine login:" "$log"; do
    if ! kill -0 "$pid" 2>/dev/null || [ "$elapsed" -ge "$limit" ]; then
        echo "FAIL: no login prompt after $elapsed seconds; last lines of the console:"
        tail -n 15 "$log"
        exit 1
    fi
    sleep 5
    elapsed=$((elapsed + 5))
done
echo "PASS: login prompt after about $elapsed seconds"
