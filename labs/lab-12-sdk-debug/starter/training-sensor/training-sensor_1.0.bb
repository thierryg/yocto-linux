SUMMARY = "Sensor report used by Lab 12"
DESCRIPTION = "Small CMake program that uses the greeting library of training-hello."
SECTION = "examples"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

DEPENDS = "training-hello"

# The whole directory is fetched, so the same tree also builds with the SDK.
SRC_URI = "file://training-sensor"
S = "${UNPACKDIR}/training-sensor"

inherit cmake
