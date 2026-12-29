# training-service: package a daemon as a systemd service.
#
# The class writes the unit and a settings file, installs both, and puts the
# settings in their own package, so that a product can replace them.
#
# Interface:
#   TRAINING_SERVICE_EXEC      Command line of the daemon, with an absolute path
#   TRAINING_SERVICE_RESTART   Restart policy of systemd
#   TRAINING_SERVICE_SETTINGS  Space-separated KEY=value pairs, may be empty
#
# The recipe installs the program itself in do_install.

inherit systemd features_check

REQUIRED_DISTRO_FEATURES += "systemd"

TRAINING_SERVICE_EXEC ??= "${bindir}/${BPN}"
TRAINING_SERVICE_RESTART ??= "on-failure"
TRAINING_SERVICE_SETTINGS ??= ""

# Private to the class
TRAINING_SERVICE_DIR = "${WORKDIR}/training-service"

SYSTEMD_SERVICE:${PN} = "${BPN}.service"

PACKAGE_BEFORE_PN += "${PN}-settings"
FILES:${PN}-settings = "${sysconfdir}/default/${BPN}"
CONFFILES:${PN}-settings = "${sysconfdir}/default/${BPN}"
RRECOMMENDS:${PN} += "${PN}-settings"

python () {
    command = d.getVar("TRAINING_SERVICE_EXEC") or ""
    if not command.startswith("/"):
        raise bb.parse.SkipRecipe("TRAINING_SERVICE_EXEC must be an absolute path, not '%s'" % command)
    for pair in (d.getVar("TRAINING_SERVICE_SETTINGS") or "").split():
        if "=" not in pair:
            raise bb.parse.SkipRecipe("TRAINING_SERVICE_SETTINGS: '%s' is not KEY=value" % pair)
}

python do_training_service() {
    name = d.getVar("BPN")
    unit = """[Unit]
Description=%s

[Service]
EnvironmentFile=-%s/default/%s
ExecStart=%s
Restart=%s
DynamicUser=yes

[Install]
WantedBy=multi-user.target
""" % (d.getVar("SUMMARY"), d.getVar("sysconfdir"), name,
       d.getVar("TRAINING_SERVICE_EXEC"), d.getVar("TRAINING_SERVICE_RESTART"))
    with open(name + ".service", "w") as f:
        f.write(unit)
    with open(name + ".default", "w") as f:
        for pair in d.getVar("TRAINING_SERVICE_SETTINGS").split():
            f.write(pair + "\n")
}
do_training_service[cleandirs] = "${TRAINING_SERVICE_DIR}"
do_training_service[dirs] = "${TRAINING_SERVICE_DIR}"
addtask training_service after do_patch before do_install

do_install:append() {
    install -D -m 0644 ${TRAINING_SERVICE_DIR}/${BPN}.service ${D}${systemd_system_unitdir}/${BPN}.service
    install -D -m 0644 ${TRAINING_SERVICE_DIR}/${BPN}.default ${D}${sysconfdir}/default/${BPN}
}
