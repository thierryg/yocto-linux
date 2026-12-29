SUMMARY = "Greeting program used by the course labs"
DESCRIPTION = "A program and a shared library that print a greeting."
SECTION = "examples"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://greeting.c \
           file://greeting.h \
           file://hello.c \
           file://Makefile \
           "

S = "${UNPACKDIR}"

EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}' 'CPPFLAGS=${CPPFLAGS}' 'LDFLAGS=${LDFLAGS}'"

do_install() {
    oe_runmake install DESTDIR=${D} BINDIR=${bindir} LIBDIR=${libdir} INCLUDEDIR=${includedir}
}
