SUMMARY = "Warning when the root file system fills up"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://training-diskwatch.sh"

S = "${UNPACKDIR}"

inherit allarch training-service

TRAINING_SERVICE_SETTINGS = "THRESHOLD=90"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0755 ${S}/training-diskwatch.sh ${D}${bindir}/training-diskwatch
}
