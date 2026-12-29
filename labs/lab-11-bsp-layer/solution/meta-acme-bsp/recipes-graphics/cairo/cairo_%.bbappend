# Without vc4graphics, meta-raspberrypi adds two options that cairo 1.18 no
# longer has, and the build stops with an invalid-packageconfig error.
PACKAGECONFIG:remove:acme-gw4 = "egl glesv2"
