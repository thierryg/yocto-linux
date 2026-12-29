require acme-gateway-image.bb

SUMMARY = "ACME gateway test image: never ship it"

# testimage needs SSH access.
IMAGE_FEATURES += "allow-empty-password allow-root-login empty-root-password ssh-server-dropbear"
