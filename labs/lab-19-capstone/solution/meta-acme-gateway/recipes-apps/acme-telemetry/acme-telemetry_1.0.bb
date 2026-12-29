SUMMARY = "Telemetry service and boot health check of the ACME gateway"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://acme-telemetry.c \
           file://acme-telemetry.service \
           file://acme-telemetry.conf \
           file://acme-health.sh \
           file://acme-health.service \
           file://fw_env.config \
           "
S = "${UNPACKDIR}"

DEPENDS = "systemd"

inherit features_check pkgconfig systemd useradd

REQUIRED_DISTRO_FEATURES = "systemd"

SYSTEMD_SERVICE:${PN} = "acme-telemetry.service acme-health.service"

USERADD_PACKAGES = "${PN}"
USERADD_PARAM:${PN} = "--system --no-create-home --home-dir /nonexistent --shell /sbin/nologin --user-group acme-telemetry"

do_compile() {
    ${CC} ${CPPFLAGS} ${CFLAGS} -Wall -Wextra $(pkg-config --cflags libsystemd) ${LDFLAGS} \
        -o acme-telemetry ${S}/acme-telemetry.c $(pkg-config --libs libsystemd)
}

do_install() {
    install -D -m 0755 ${B}/acme-telemetry ${D}${bindir}/acme-telemetry
    install -D -m 0755 ${S}/acme-health.sh ${D}${sbindir}/acme-health
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/acme-telemetry.service ${S}/acme-health.service ${D}${systemd_system_unitdir}/
    sed -i -e 's,/usr/bin/,${bindir}/,g' -e 's,/usr/sbin/,${sbindir}/,g' \
        ${D}${systemd_system_unitdir}/*.service
    install -D -m 0644 ${S}/acme-telemetry.conf ${D}${nonarch_libdir}/tmpfiles.d/acme-telemetry.conf
    install -D -m 0644 ${S}/fw_env.config ${D}${sysconfdir}/fw_env.config
}

FILES:${PN} += "${nonarch_libdir}/tmpfiles.d"

RDEPENDS:${PN} = "libubootenv-bin"
