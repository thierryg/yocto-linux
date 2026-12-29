# Lab 4 starter: a second recipe, which uses the library of training-hello.
SUMMARY = "Program that links with libgreeting"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://greeter.c"
S = "${UNPACKDIR}"

DEPENDS = "training-hello"

do_compile() {
    ${CC} ${CPPFLAGS} ${CFLAGS} ${LDFLAGS} -o greeter ${S}/greeter.c -lgreeting
}

do_install() {
    install -D -m 0755 ${B}/greeter ${D}${bindir}/training-greeter
}
