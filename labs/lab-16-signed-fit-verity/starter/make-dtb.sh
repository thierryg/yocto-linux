#!/bin/sh
# Lab 16: add the public key to the device tree of the QEMU machine.
# usage: make-dtb.sh <key directory> <key name> <output.dtb>
# Run it in the build directory, with the build environment loaded.
#
# On a board, OE-Core stores this key in the device tree appended to U-Boot.
# The QEMU virt machine passes its own device tree to U-Boot instead, so the
# key must be in that one.
set -eu

[ $# -eq 3 ] || { echo "usage: make-dtb.sh <key directory> <key name> <output.dtb>"; exit 1; }
keys=$(cd "$1" && pwd)
name=$2
case $3 in /*) out=$3 ;; *) out=$PWD/$3 ;; esac

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# QEMU writes the device tree of this exact machine, then exits.
rm -f "$out"
runqemu training-verity-image wic nographic slirp snapshot \
    qemuparams="-machine dumpdtb=$out" </dev/null >"$tmp/log" 2>&1 || true
[ -s "$out" ] || { cat "$tmp/log"; echo "FAIL: QEMU did not write $out"; exit 1; }

# Sign an empty FIT image: the useful effect is the key written by -K. With
# -r, U-Boot must find a valid signature made with this key.
oe-run-native u-boot-tools-native uboot-mkimage -f auto-conf \
    -k "$keys" -g "$name" -o sha256,rsa2048 \
    -K "$out" -r -d /dev/null "$tmp/unused.itb" >"$tmp/log" 2>&1 \
    || { cat "$tmp/log"; exit 1; }
echo "Created $out"
