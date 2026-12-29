#!/bin/sh
# Lab 16: boot the correct image, two modified ones, and one signed by a foreign key.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v runqemu >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }
python3 -c 'import pexpect' 2>/dev/null || { echo "FAIL: install python3-pexpect"; exit 1; }

starter=$(cd "$(dirname "$0")/starter" && pwd)
deploy=$(bitbake-getvar --value DEPLOY_DIR_IMAGE | tail -n 1)
image="$deploy/training-verity-image-qemuarm64.rootfs"

[ -e "$image.wic" ] || { echo "FAIL: build training-verity-image first"; exit 1; }
[ -e lab16.dtb ] || { echo "FAIL: create lab16.dtb with make-dtb.sh first"; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"; rm -f "$deploy"/verify-*.rootfs.wic' EXIT

"$starter/gen-keys.sh" "$work/keys" >/dev/null
"$starter/make-dtb.sh" "$work/keys" lab16-dev "$work/foreign.dtb" >/dev/null
python3 "$starter/tamper.py" fit "$image.wic" "$deploy/verify-fit.rootfs.wic" >/dev/null
python3 "$starter/tamper.py" rootfs "$image.wic" "$deploy/verify-rootfs.rootfs.wic" >/dev/null

python3 - "$image" "$deploy" "$work/foreign.dtb" "$PWD/lab16.dtb" <<'PY'
import sys

import pexpect

image, deploy, foreign_dtb, good_dtb = sys.argv[1:]
failures = 0
PROMPT = r"root@qemuarm64:~# "


def check(ok, text):
    global failures
    print(("PASS: " if ok else "FAIL: ") + text, flush=True)
    failures += not ok


def boot(name, disk, dtb):
    """Start QEMU. Return the process and True if Linux reached the login prompt."""
    qemu = pexpect.spawn(
        "runqemu",
        [image + ".qemuboot.conf", disk, "nographic", "slirp", "snapshot", "qemuparams=-dtb " + dtb],
        timeout=600, encoding="utf-8", codec_errors="replace",
    )
    qemu.logfile_read = open("lab16-%s.log" % name, "w", encoding="utf-8")
    found = qemu.expect(["login: ", "LAB16: boot refused", pexpect.EOF, pexpect.TIMEOUT])
    return qemu, found


def run(qemu, command):
    qemu.sendline(command)
    qemu.expect(PROMPT)
    return qemu.before


def login(qemu):
    qemu.sendline("root")
    qemu.expect(PROMPT)


qemu, found = boot("good", image + ".wic", good_dtb)
check(found == 0, "the signed image boots")
if found == 0:
    login(qemu)
    check("/dev/mapper" in run(qemu, "mount | grep ' / '"), "the root file system is on dm-verity")
    check("Hello" in run(qemu, "training-hello"), "training-hello runs")
qemu.close(force=True)

qemu, found = boot("fit", deploy + "/verify-fit.rootfs.wic", good_dtb)
check(found == 1, "U-Boot refuses a modified FIT image")
qemu.close(force=True)

qemu, found = boot("key", image + ".wic", foreign_dtb)
check(found == 1, "U-Boot refuses a FIT image signed with another key")
qemu.close(force=True)

qemu, found = boot("rootfs", deploy + "/verify-rootfs.rootfs.wic", good_dtb)
if found == 0:
    login(qemu)
    output = run(qemu, "training-hello")
    check("Hello" not in output and "corrupt" in run(qemu, "dmesg | grep verity"),
          "dm-verity detects a modified block of the root file system")
else:
    check(False, "the image with a modified libgreeting.so.1 did not reach the login prompt")
qemu.close(force=True)
sys.exit(1 if failures else 0)
PY
