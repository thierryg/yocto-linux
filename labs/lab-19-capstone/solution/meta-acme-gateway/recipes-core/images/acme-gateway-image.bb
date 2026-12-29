require recipes-core/images/acme-image.bb

SUMMARY = "ACME gateway image with A/B slots and signed updates"

IMAGE_INSTALL += "acme-telemetry rauc"

# ext4 is the content of a slot, for the update bundle. wic is the full disk,
# for production.
IMAGE_FSTYPES = "ext4 wic wic.zst wic.bmap"
WKS_FILE = "acme-gateway.wks.in"
do_image_wic[depends] += "${PN}:do_image_ext4"
QB_DEFAULT_FSTYPE:qemuarm64 = "wic"
QB_FSINFO:qemuarm64 = "wic:kernel-in-fs"

acme_gateway_mounts() {
    install -d ${IMAGE_ROOTFS}/bootenv ${IMAGE_ROOTFS}/data
    # The same fstab serves both slots: it names only the shared partitions.
    echo "PARTLABEL=boot /bootenv vfat defaults,sync 0 0" >> ${IMAGE_ROOTFS}${sysconfdir}/fstab
    echo "PARTLABEL=data /data ext4 defaults,noatime 0 2" >> ${IMAGE_ROOTFS}${sysconfdir}/fstab
}
ROOTFS_POSTPROCESS_COMMAND += "acme_gateway_mounts"

# With a read-only root, volatile-binds mounts a writable /var/lib during the
# boot. This unit of systemd-networkd writes there, but is not ordered after it.
acme_gateway_order_networkd() {
    dropin=${IMAGE_ROOTFS}${systemd_system_unitdir}/systemd-networkd-persistent-storage.service.d
    install -d $dropin
    printf '[Unit]\nAfter=var-volatile-lib.service\n' > $dropin/10-volatile-lib.conf
}
ROOTFS_POSTPROCESS_COMMAND += "acme_gateway_order_networkd"
