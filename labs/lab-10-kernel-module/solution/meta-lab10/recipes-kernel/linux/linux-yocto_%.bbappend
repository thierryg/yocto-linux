FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += "file://lab10-kmeta;type=kmeta;name=lab10-kmeta;destsuffix=lab10-kmeta"
KERNEL_FEATURES:append = " features/watchdog/watchdog.scc"
