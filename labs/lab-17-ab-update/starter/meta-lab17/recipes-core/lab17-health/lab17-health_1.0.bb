SUMMARY = "Boot health check and U-Boot environment access"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://lab17-health.service \
           file://lab17-health.sh \
           file://fw_env.config \
           "
S = "${UNPACKDIR}"

inherit systemd features_check

REQUIRED_DISTRO_FEATURES = "systemd"
SYSTEMD_SERVICE:${PN} = "lab17-health.service"

do_install() {
    install -D -m 0755 ${S}/lab17-health.sh ${D}${sbindir}/lab17-health
    install -D -m 0644 ${S}/lab17-health.service ${D}${systemd_system_unitdir}/lab17-health.service
    sed -i -e 's,@SBINDIR@,${sbindir},g' ${D}${systemd_system_unitdir}/lab17-health.service
    install -D -m 0644 ${S}/fw_env.config ${D}${sysconfdir}/fw_env.config
}

RDEPENDS:${PN} = "libubootenv-bin training-hello"
