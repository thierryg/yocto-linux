# Lab 8 starter: add a legal notice above the login prompt.
do_install:append() {
    echo "Property of ACME. Authorized use only." >> ${D}${sysconfdir}/issue
}
