SUMMARY = "U-Boot script that boots one of the two root file system slots"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://boot.cmd"
S = "${UNPACKDIR}"

DEPENDS = "u-boot-tools-native"
INHIBIT_DEFAULT_DEPS = "1"

inherit deploy nopackages

# The script names a virtio disk and an Arm64 kernel.
COMPATIBLE_MACHINE = "qemuarm64"
PACKAGE_ARCH = "${MACHINE_ARCH}"

do_compile() {
    mkimage -A arm64 -T script -C none -n "ACME slot selection" -d ${S}/boot.cmd ${B}/boot.scr
}

do_deploy() {
    install -m 0644 ${B}/boot.scr ${DEPLOYDIR}/
}
addtask deploy after do_compile before do_build
