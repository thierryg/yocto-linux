FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI:append:acme-gateway = " file://acme-env.cfg"
