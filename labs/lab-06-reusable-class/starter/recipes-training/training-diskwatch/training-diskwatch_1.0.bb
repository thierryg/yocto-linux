SUMMARY = "Warning when the root file system fills up"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://training-diskwatch.sh \
           file://training-diskwatch.service \
           file://training-diskwatch.default \
           "

S = "${UNPACKDIR}"

inherit allarch systemd features_check

REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "training-diskwatch.service"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0755 ${S}/training-diskwatch.sh ${D}${bindir}/training-diskwatch
    install -D -m 0644 ${S}/training-diskwatch.service ${D}${systemd_system_unitdir}/training-diskwatch.service
    install -D -m 0644 ${S}/training-diskwatch.default ${D}${sysconfdir}/default/training-diskwatch
}

PACKAGE_BEFORE_PN = "${PN}-settings"
FILES:${PN}-settings = "${sysconfdir}/default/training-diskwatch"
CONFFILES:${PN}-settings = "${sysconfdir}/default/training-diskwatch"
RRECOMMENDS:${PN} += "${PN}-settings"
