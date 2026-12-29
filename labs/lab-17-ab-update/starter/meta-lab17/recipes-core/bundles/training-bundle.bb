SUMMARY = "RAUC bundle for the root file system of training-ota-image"
LICENSE = "MIT"

inherit bundle

RAUC_BUNDLE_COMPATIBLE = "training-qemuarm64"
RAUC_BUNDLE_VERSION = "${LAB17_VERSION}"
RAUC_BUNDLE_FORMAT = "verity"

LAB17_VERSION ?= "1.0"

RAUC_BUNDLE_SLOTS = "rootfs"
RAUC_SLOT_rootfs = "training-ota-image"
RAUC_SLOT_rootfs[fstype] = "ext4"
