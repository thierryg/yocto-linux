SUMMARY = "Board identification tool"
DESCRIPTION = "Prints the board model, the kernel release, and a label from a configuration file."
SECTION = "console/utils"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=6c81fb4d3ac75247714b74270e8989da"

SRC_URI = "file://${BP}.tar.gz"

inherit pkgconfig

PACKAGECONFIG ??= "json"
PACKAGECONFIG[json] = "WITH_JSON=1,WITH_JSON=0,json-c"

# The makefile assigns these variables, so only the command line of make can replace them.
EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}' 'CPPFLAGS=${CPPFLAGS}' 'LDFLAGS=${LDFLAGS}' \
                'PREFIX=${prefix}' 'SYSCONFDIR=${sysconfdir}' ${PACKAGECONFIG_CONFARGS}"

do_install() {
    oe_runmake install DESTDIR=${D}
}

CONFFILES:${PN} = "${sysconfdir}/boardinfo.conf"
