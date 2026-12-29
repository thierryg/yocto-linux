SUMMARY = "Kernel module that counts periodic beats"
SECTION = "kernel/modules"
LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-2.0-only;md5=801f80980d171dd6425610833a22dbe6"

inherit module

SRC_URI = "file://Makefile \
           file://training_beat.c \
           "

S = "${UNPACKDIR}"

# The names are those of the .ko file, not those of the package.
KERNEL_MODULE_AUTOLOAD += "training_beat"
KERNEL_MODULE_PROBECONF += "training_beat"
module_conf_training_beat = "options training_beat interval=2"

# Without this line, BitBake looks for the name in the kernel recipe.
RPROVIDES:${PN} += "kernel-module-training-beat"
