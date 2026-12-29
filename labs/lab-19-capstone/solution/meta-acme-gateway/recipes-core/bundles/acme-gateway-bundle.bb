SUMMARY = "Signed update bundle of the ACME gateway"
LICENSE = "MIT"

inherit bundle

RAUC_BUNDLE_COMPATIBLE = "acme-gateway-${MACHINE}"
RAUC_BUNDLE_VERSION = "${ACME_RELEASE}"
RAUC_BUNDLE_FORMAT = "verity"

RAUC_BUNDLE_SLOTS = "rootfs"
RAUC_SLOT_rootfs = "acme-gateway-image"
RAUC_SLOT_rootfs[fstype] = "ext4"
