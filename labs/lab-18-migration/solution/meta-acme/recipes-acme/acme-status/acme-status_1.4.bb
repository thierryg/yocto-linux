SUMMARY = "Status report of the Acme gateway"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://acme-status.sh \
           file://acme-status.service \
           "

S = "${UNPACKDIR}"

inherit systemd allarch

SYSTEMD_SERVICE:${PN} = "acme-status.service"

do_install() {
    install -D -m 0755 ${UNPACKDIR}/acme-status.sh ${D}${bindir}/acme-status
    install -D -m 0644 ${UNPACKDIR}/acme-status.service \
        ${D}${systemd_system_unitdir}/acme-status.service
}
