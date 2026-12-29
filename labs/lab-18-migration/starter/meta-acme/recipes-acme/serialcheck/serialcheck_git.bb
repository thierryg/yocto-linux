SUMMARY = "Serial port test tool used on the Acme production line"
HOMEPAGE = "https://github.com/nsekhar/serialcheck"
LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"

PV = "1.0+git"
SRC_URI = "git://github.com/nsekhar/serialcheck.git;protocol=https"
SRCREV = "45eb2ffa5378396e85432872833890b0a1cba872"

S = "${WORKDIR}/git"

inherit autotools
