SUMMARY = "Minimal image for the course labs"
LICENSE = "MIT"

inherit core-image

IMAGE_FEATURES += "ssh-server-dropbear allow-empty-password empty-root-password allow-root-login"
IMAGE_INSTALL:append = " training-hello"
