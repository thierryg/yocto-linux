# The key directory is outside the layers. An absolute file:// URI would recreate
# the whole path in UNPACKDIR, so give the directory and keep a simple file name.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:${LAB17_KEYDIR}:"

PACKAGE_ARCH = "${MACHINE_ARCH}"
