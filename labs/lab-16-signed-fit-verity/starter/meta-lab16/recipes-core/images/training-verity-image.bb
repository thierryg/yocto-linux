require recipes-training/images/training-image.bb

SUMMARY = "Training image on a read-only root file system protected by dm-verity"

IMAGE_FEATURES += "read-only-rootfs"

# dm-verity-img adds ext4.verity to this list.
IMAGE_FSTYPES = "wic"
WKS_FILE = "lab16-verity.wks.in"

# The boot partition holds the FIT image, which holds the initramfs, which
# holds the root hash of the ext4 image. There is no loop: the initramfs
# waits for do_image_ext4, and only do_image_wic waits for the FIT image.
do_image_wic[depends] += "linux-yocto-fitimage:do_deploy"
IMAGE_BOOT_FILES = "fitImage"

# runqemu starts u-boot.bin from the deploy directory, not from the disk.
do_build[depends] += "u-boot:do_deploy"
