SUMMARY = "JSON parser vendored by the application team"
DESCRIPTION = "Only cJSON.c is built. The optional cJSON_Utils.c (JSON Patch and JSON Pointer) is left out."
HOMEPAGE = "https://github.com/DaveGamble/cJSON"
SECTION = "libs"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=218947f77e8cb8e2fa02918dc41c50d0"

SRC_URI = "git://github.com/DaveGamble/cJSON.git;branch=master;protocol=https \
           file://CVE-2023-53154.patch \
           file://CVE-2024-31755.patch \
           "
SRCREV = "87d8f0961a01bf09bef98ff89bae9fdec42181ee"

# The recipe name is not the name used by the CVE databases.
CVE_PRODUCT = "davegamble:cjson cjson_project:cjson"

# JSON Patch and JSON Pointer live in cJSON_Utils.c, which do_compile does not build.
CVE_STATUS_GROUPS = "CVE_STATUS_NO_UTILS"
CVE_STATUS_NO_UTILS = " \
    CVE-2025-57052 \
    CVE-2026-29036 \
    CVE-2026-67215 \
    CVE-2026-67217 \
    CVE-2026-87933 \
"
CVE_STATUS_NO_UTILS[status] = "not-applicable-config: the flaw is in cJSON_Utils.c, which this recipe does not build"

# Real and not fixed in a release: keep it visible until it is.
CVE_STATUS[CVE-2026-67216] = "vulnerable-investigating: cJSON_Compare() is exported, no product code calls it, no upstream fix yet"

do_compile() {
    ${CC} ${CPPFLAGS} ${CFLAGS} -fPIC -shared ${LDFLAGS} \
        -Wl,-soname,libtraining-cjson.so.1 \
        -o libtraining-cjson.so.${PV} ${S}/cJSON.c -lm
}

do_install() {
    install -d ${D}${libdir} ${D}${includedir}/training-cjson
    install -m 0755 libtraining-cjson.so.${PV} ${D}${libdir}/
    ln -s libtraining-cjson.so.${PV} ${D}${libdir}/libtraining-cjson.so.1
    ln -s libtraining-cjson.so.1 ${D}${libdir}/libtraining-cjson.so
    install -m 0644 ${S}/cJSON.h ${D}${includedir}/training-cjson/
}
