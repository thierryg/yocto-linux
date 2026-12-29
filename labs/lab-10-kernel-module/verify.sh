#!/bin/sh
# Lab 10: check the kernel configuration, the module package, and the image.
# Run it in the build directory, with the build environment loaded.
# With TARGET set to an ssh command, it also checks the running target:
#   TARGET="ssh -p 2222 root@localhost" verify.sh
set -u

command -v bitbake-getvar >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

status=0
check() {
    # check <description> <command...>
    what=$1; shift
    if "$@" >/dev/null 2>&1; then
        echo "PASS: $what"
    else
        echo "FAIL: $what"
        status=1
    fi
}
in_list() { oe-pkgdata-util list-pkg-files kernel-module-training-beat | grep -q "$1"; }
target() { $TARGET "$1"; }

config=$(bitbake-getvar --value -r virtual/kernel STAGING_KERNEL_BUILDDIR)/.config
manifest=$(bitbake-getvar --value -r lab10-image DEPLOY_DIR_IMAGE)/$(bitbake-getvar --value -r lab10-image IMAGE_LINK_NAME).manifest

check "CONFIG_WATCHDOG is built in" grep -qx 'CONFIG_WATCHDOG=y' "$config"
check "CONFIG_SOFT_WATCHDOG is a module" grep -qx 'CONFIG_SOFT_WATCHDOG=m' "$config"
check "the pretimeout of softdog is enabled" grep -qx 'CONFIG_SOFT_WATCHDOG_PRETIMEOUT=y' "$config"
check "the package holds training_beat.ko" in_list 'training_beat\.ko'
check "the package asks for autoloading" in_list 'modules-load\.d/training_beat\.conf'
check "the package sets the module options" in_list 'modprobe\.d/training_beat\.conf'
check "the image contains training_beat" grep -q '^kernel-module-training-beat' "$manifest"
check "the image contains softdog" grep -q '^kernel-module-softdog' "$manifest"

if [ -n "${TARGET:-}" ]; then
    check "the module is loaded on the target" target 'grep -q "^training_beat " /proc/modules'
    check "the interval is 2 seconds" target 'grep -qx 2 /sys/module/training_beat/parameters/interval'
else
    echo "NOTE: set TARGET to check the running target too"
fi
exit $status
