require acme-image.bb

SUMMARY = "ACME gateway development image: never ship it"

# Passwordless root and an SSH server, for the bench only.
IMAGE_FEATURES += "\
    allow-empty-password \
    allow-root-login \
    empty-root-password \
    ssh-server-dropbear \
"
IMAGE_INSTALL += "strace"
