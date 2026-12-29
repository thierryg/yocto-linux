SUMMARY = "JSON parser vendored by the application team"
DESCRIPTION = "Only cJSON.c is built. The optional cJSON_Utils.c (JSON Patch and JSON Pointer) is left out."
HOMEPAGE = "https://github.com/DaveGamble/cJSON"
SECTION = "libs"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=218947f77e8cb8e2fa02918dc41c50d0"

SRC_URI = "git://github.com/DaveGamble/cJSON.git;branch=master;protocol=https"
SRCREV = "87d8f0961a01bf09bef98ff89bae9fdec42181ee"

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
