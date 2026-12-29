#!/bin/sh
# Lab 11: check the machine configuration and the image of the custom board.
# Run it in the build directory, with the build environment loaded.
# With the argument --config, it checks only the configuration, without a build.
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
# contains <variable> <word>: the word is in the space- or colon-separated value
contains() { value "$1" | tr ' :\t' '\n\n\n' | grep -qxF "$2"; }
value() { bitbake-getvar --value -r core-image-minimal "$1"; }
lacks() { ! contains "$@"; }

check "MACHINE is acme-gw4" contains MACHINE acme-gw4
check "the raspberrypi4 override is active" contains MACHINEOVERRIDES raspberrypi4
check "the rpi override is active" contains MACHINEOVERRIDES rpi
check "the machine has an RTC" contains MACHINE_FEATURES rtc
check "the machine has no Wi-Fi" lacks MACHINE_FEATURES wifi
check "the device tree goes to the boot partition" \
    contains IMAGE_BOOT_FILES 'devicetree/acme-gw4.dtb;acme-gw4.dtb'
check "the custom kickstart file is found" sh -c \
    'bitbake-getvar --value -r core-image-minimal WKS_FULL_PATH | grep -q /acme-gw4.wks'

[ "${1:-}" = --config ] && exit $status

deploy=$(value DEPLOY_DIR_IMAGE)
check "the device tree names the board" grep -aq 'acme,gw4' "$deploy/devicetree/acme-gw4.dtb"
check "config.txt selects the device tree" \
    grep -qx 'device_tree=acme-gw4.dtb' "$deploy/bootfiles/config.txt"
check "U-Boot is deployed" test -s "$deploy/u-boot.bin"
check "the disk image is deployed" test -s "$deploy/$(value IMAGE_LINK_NAME).wic.zst"
exit $status
