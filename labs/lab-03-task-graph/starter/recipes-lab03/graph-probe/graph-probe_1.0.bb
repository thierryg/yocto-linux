# Lab 3: one task per type of dependency. The tasks only print a message.
SUMMARY = "Recipe with one task per dependency type"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
EXCLUDE_FROM_WORLD = "1"
INHIBIT_DEFAULT_DEPS = "1"

DEPENDS = "zlib"
RDEPENDS:${PN} = "training-hello"

inherit nopackages

do_configure[noexec] = "1"
do_compile[noexec] = "1"
do_install[noexec] = "1"

python do_probe() {
    bb.plain("%s runs for %s" % (d.getVar("BB_CURRENTTASK"), d.getVar("PN")))
}

# After a task of the same recipe
addtask probe after do_compile

# After a task of each recipe in DEPENDS
do_probe_build() {
    bbplain "probe_build runs"
}
do_probe_build[deptask] = "do_populate_sysroot"
addtask probe_build

# After a task of each recipe that provides an RDEPENDS package
do_probe_run() {
    bbplain "probe_run runs"
}
do_probe_run[rdeptask] = "do_packagedata"
addtask probe_run

# After a task of a named recipe
do_probe_named() {
    bbplain "probe_named runs"
}
do_probe_named[depends] = "quilt-native:do_populate_sysroot"
addtask probe_named

# After a task of every recipe that can be reached
do_probe_all() {
    bbplain "probe_all runs"
}
do_probe_all[recrdeptask] = "do_populate_lic"
addtask probe_all
