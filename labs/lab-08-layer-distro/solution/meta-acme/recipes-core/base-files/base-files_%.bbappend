# The "acme" override limits the change to builds that select the distro.
# Without it, adding the layer would change base-files for every distro.
do_install:append:acme() {
    echo "Property of ACME. Authorized use only." >> ${D}${sysconfdir}/issue
}
