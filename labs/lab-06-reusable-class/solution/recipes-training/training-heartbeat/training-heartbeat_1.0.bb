SUMMARY = "Periodic heartbeat in the system log"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://training-heartbeat.sh"

S = "${UNPACKDIR}"

inherit allarch training-service

TRAINING_SERVICE_SETTINGS = "INTERVAL=30"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0755 ${S}/training-heartbeat.sh ${D}${bindir}/training-heartbeat
}
