SUMMARY = "Acme gateway image"
LICENSE = "MIT"

inherit core-image

IMAGE_FEATURES += "allow-empty-password allow-root-login empty-root-password"
IMAGE_INSTALL:append = " acme-status serialcheck"

IMAGE_FSTYPES = "ext4 wic"
WKS_FILE = "acme-gateway.wks"
