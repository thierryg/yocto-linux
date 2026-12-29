# Lab 16: signed FIT image and dm-verity on qemuarm64.
# In conf/local.conf: require conf/lab16.inc

# --- Signature of the FIT image ---
LAB16_KEYDIR ?= "${TOPDIR}/lab16-keys"
UBOOT_SIGN_ENABLE = "1"
UBOOT_SIGN_KEYDIR = "${LAB16_KEYDIR}"
UBOOT_SIGN_KEYNAME = "lab16-dev"
FIT_HASH_ALG = "sha256"
FIT_SIGN_ALG = "rsa2048"

# The kernel recipe deploys linux.bin and linux_comp for linux-yocto-fitimage.
KERNEL_CLASSES += "kernel-fit-extra-artifacts"

# RAM of the QEMU virt machine starts at 0x40000000.
UBOOT_LOADADDRESS = "0x40400000"
UBOOT_ENTRYPOINT = "0x40400000"

# --- dm-verity, from meta-security ---
# "security" makes meta-security add CONFIG_DM_VERITY to linux-yocto.
DISTRO_FEATURES:append = " security"
IMAGE_CLASSES += "dm-verity-img"
DM_VERITY_IMAGE = "training-verity-image"
DM_VERITY_IMAGE_TYPE = "ext4"

# The initramfs holds the root hash. It goes into the FIT image as a ramdisk.
INITRAMFS_IMAGE = "dm-verity-image-initramfs"
INITRAMFS_IMAGE_BUNDLE = "0"

# --- runqemu: start U-Boot, which loads everything from the disk ---
QB_DEFAULT_BIOS = "u-boot.bin"
QB_DEFAULT_FSTYPE = "wic"
QB_FSINFO = "wic:kernel-in-fs"
QB_DRIVE_TYPE = "/dev/vd"
QB_MEM = "-m 1024"
