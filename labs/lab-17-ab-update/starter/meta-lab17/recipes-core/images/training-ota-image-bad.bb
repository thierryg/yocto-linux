require training-ota-image.bb

SUMMARY = "Update that boots but fails its health check, on purpose"

LAB17_VERSION = "3.0-bad"

# Make the application fail: it is no longer executable.
lab17_break() {
    chmod a-x ${IMAGE_ROOTFS}${bindir}/training-hello
}
ROOTFS_POSTPROCESS_COMMAND += "lab17_break"
