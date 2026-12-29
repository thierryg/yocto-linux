require recipes-training/images/training-image.bb

SUMMARY = "Training image with two root file system slots and RAUC"

# Version shown on the target. Change it in local.conf to build an update.
LAB17_VERSION ?= "1.0"

# The kernel is in the root file system, so that a slot is complete by itself.
IMAGE_INSTALL:append = " rauc lab17-health kernel-image-image"
IMAGE_FEATURES += "read-only-rootfs"

IMAGE_FSTYPES = "ext4 wic"
WKS_FILE = "lab17-ab.wks.in"
IMAGE_BOOT_FILES = "boot.scr"
do_image_wic[depends] += "lab17-bootscript:do_deploy ${PN}:do_image_ext4"

lab17_rootfs() {
    echo "${LAB17_VERSION}" > ${IMAGE_ROOTFS}${sysconfdir}/lab17-version
    install -d ${IMAGE_ROOTFS}/bootenv ${IMAGE_ROOTFS}/data
    # The same fstab serves both slots: it names only the shared partitions.
    echo "PARTLABEL=boot /bootenv vfat defaults,sync 0 0" >> ${IMAGE_ROOTFS}${sysconfdir}/fstab
    echo "PARTLABEL=data /data ext4 defaults 0 2" >> ${IMAGE_ROOTFS}${sysconfdir}/fstab
}
ROOTFS_POSTPROCESS_COMMAND += "lab17_rootfs"

# runqemu starts u-boot.bin from the deploy directory, not from the disk.
do_build[depends] += "u-boot:do_deploy"
