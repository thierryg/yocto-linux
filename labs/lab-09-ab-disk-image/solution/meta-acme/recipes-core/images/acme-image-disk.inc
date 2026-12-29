# A/B disk image: layout in files/wic/acme-ab.wks.in

IMAGE_FSTYPES = "wic.zst wic.bmap"
WKS_FILE = "acme-ab.wks.in"

# Expanded by BitBake in the .wks.in file
ACME_DISK ?= "vda"
ACME_BOOT_SIZE ?= "64M"
ACME_SLOT_SIZE ?= "512M"
ACME_DATA_SIZE ?= "128M"

# Boot partition: only the script that selects a slot. The kernel is a
# package, so each slot carries the kernel that matches its modules.
IMAGE_BOOT_FILES = "boot.scr"
do_image_wic[depends] += "acme-boot-script:do_deploy"
IMAGE_INSTALL += "kernel-image"
WKS_FILE_DEPENDS_BOOTLOADERS = ""

# Nothing writes to a slot after it was flashed. State lives in /data.
IMAGE_FEATURES += "read-only-rootfs"
ROOTFS_POSTPROCESS_COMMAND += "acme_mount_points"
acme_mount_points() {
    install -d ${IMAGE_ROOTFS}/data
}

# runqemu: boot the disk through U-Boot, as on a real board.
EXTRA_IMAGEDEPENDS:append:qemuarm64 = " u-boot:do_deploy"
QB_DEFAULT_FSTYPE:qemuarm64 = "wic.zst"
QB_DEFAULT_BIOS:qemuarm64 = "u-boot.bin"
QB_DEFAULT_KERNEL:qemuarm64 = "none"
QB_FSINFO:qemuarm64 = "wic:no-kernel-in-fs"
QB_DRIVE_TYPE:qemuarm64 = "/dev/vd"
QB_MEM:qemuarm64 = "-m 512"
