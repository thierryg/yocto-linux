#!/bin/sh
# Lab 17: install a good update, then a broken one, and check the rollback.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v runqemu >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }
python3 -c 'import pexpect' 2>/dev/null || { echo "FAIL: install python3-pexpect"; exit 1; }

deploy=$(bitbake-getvar --value DEPLOY_DIR_IMAGE | tail -n 1)
for file in lab17-factory.rootfs.wic training-ota-image-qemuarm64.rootfs.qemuboot.conf \
            training-bundle-qemuarm64.raucb training-bundle-bad-qemuarm64.raucb; do
    [ -e "$deploy/$file" ] || { echo "FAIL: $deploy/$file is missing"; exit 1; }
done

trap 'rm -f "$deploy/verify-device.rootfs.wic"' EXIT
cp "$deploy/lab17-factory.rootfs.wic" "$deploy/verify-device.rootfs.wic"

python3 - "$deploy" <<'PY'
import functools
import http.server
import os
import sys
import threading

import pexpect

deploy = sys.argv[1]
failures = 0
PROMPT = r"root@qemuarm64:\S*# "


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=deploy))
threading.Thread(target=server.serve_forever, daemon=True).start()
URL = "http://10.0.2.2:%d/" % server.server_port


def check(ok, text):
    global failures
    print(("PASS: " if ok else "FAIL: ") + text, flush=True)
    failures += not ok
    if not ok:
        qemu.close(force=True)
        sys.exit(1)


def run(command, timeout=600):
    """Run a command on the target. Return (exit status, output)."""
    qemu.sendline(command + '; echo "status=$?."')
    qemu.expect(r"status=(\d+)\.", timeout=timeout)
    status, output = int(qemu.match.group(1)), qemu.before
    qemu.expect(PROMPT)
    return status, output


def login():
    """Wait for the login prompt. Return the slots that U-Boot tried."""
    slots = []
    while True:
        found = qemu.expect([r"LAB17: slot (\w), attempts left", "login: "], timeout=900)
        if found == 1:
            break
        slots.append(qemu.match.group(1))
    qemu.sendline("root")
    qemu.expect(PROMPT)
    # Wait until mark-good has run
    run("systemctl is-system-running --wait >/dev/null")
    return slots


def install(bundle):
    status, _ = run("wget -q -O /data/update.raucb %s%s" % (URL, bundle))
    check(status == 0, "the device downloads " + bundle)
    status, output = run("rauc install /data/update.raucb", timeout=1800)
    check(status == 0, "RAUC installs " + bundle)
    qemu.sendline("reboot")


def version():
    return run("cat /etc/lab17-version")[1]


qemu = pexpect.spawn(
    "runqemu",
    [deploy + "/training-ota-image-qemuarm64.rootfs.qemuboot.conf", deploy + "/verify-device.rootfs.wic",
     "nographic", "slirp", "qemuparams=-action reboot=reset"],
    timeout=600, encoding="utf-8", codec_errors="replace",
)
qemu.logfile_read = open("lab17-verify.log", "w", encoding="utf-8")

check(login() == ["A"], "the factory image starts in slot A")
first = version()
check("BOOT_A_LEFT=3" in run("fw_printenv BOOT_A_LEFT")[1], "mark-good restored the boot counter")

install("training-bundle-qemuarm64.raucb")
check(login() == ["B"], "the update starts in slot B")
second = version()
check("1.0" in first and "1.0" not in second, "the version changed")
check("BOOT_B_LEFT=3" in run("fw_printenv BOOT_B_LEFT")[1], "the update is marked good")

if os.path.exists(deploy + "/foreign.raucb"):
    run("wget -q -O /data/update.raucb %sforeign.raucb" % URL)
    status, output = run("rauc install /data/update.raucb")
    check(status != 0 and "signature" in output.lower(), "RAUC refuses a bundle signed by another CA")

install("training-bundle-bad-qemuarm64.raucb")
slots = login()
check(slots == ["A", "A", "A", "B"], "the broken update gets 3 attempts, then slot B returns: " + " ".join(slots))
check(version() == second, "the device runs the previous version again")

qemu.close(force=True)
sys.exit(1 if failures else 0)
PY
