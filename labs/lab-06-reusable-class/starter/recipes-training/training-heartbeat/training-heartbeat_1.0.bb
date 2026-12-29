SUMMARY = "Periodic heartbeat in the system log"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://training-heartbeat.sh \
           file://training-heartbeat.service \
           file://training-heartbeat.default \
           "

S = "${UNPACKDIR}"

inherit allarch systemd features_check

REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "training-heartbeat.service"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0755 ${S}/training-heartbeat.sh ${D}${bindir}/training-heartbeat
    install -D -m 0644 ${S}/training-heartbeat.service ${D}${systemd_system_unitdir}/training-heartbeat.service
    install -D -m 0644 ${S}/training-heartbeat.default ${D}${sysconfdir}/default/training-heartbeat
}

PACKAGE_BEFORE_PN = "${PN}-settings"
FILES:${PN}-settings = "${sysconfdir}/default/training-heartbeat"
CONFFILES:${PN}-settings = "${sysconfdir}/default/training-heartbeat"
RRECOMMENDS:${PN} += "${PN}-settings"
