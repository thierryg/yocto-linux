SUMMARY = "Runtime packages common to all ACME products"

inherit packagegroup

RDEPENDS:${PN} = "\
    ca-certificates \
    iproute2 \
    procps \
"
