# Lab 17: A/B update with RAUC on qemuarm64.
# In conf/local.conf: require conf/lab17.inc

# meta-rauc adds dm-verity, SquashFS, and loop devices to linux-yocto.
DISTRO_FEATURES:append = " rauc"

# Keys created by gen-keys.sh
LAB17_KEYDIR ?= "${TOPDIR}/lab17-keys"
RAUC_KEYRING_FILE = "ca.cert.pem"
RAUC_KEY_FILE = "${LAB17_KEYDIR}/signing.key.pem"
RAUC_CERT_FILE = "${LAB17_KEYDIR}/signing.cert.pem"

# runqemu: start U-Boot, which chooses the slot
QB_DEFAULT_BIOS = "u-boot.bin"
QB_DEFAULT_FSTYPE = "wic"
QB_FSINFO = "wic:kernel-in-fs"
QB_DRIVE_TYPE = "/dev/vd"
QB_MEM = "-m 1024"
