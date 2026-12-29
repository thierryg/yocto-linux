require recipes-training/images/training-image.bb

SUMMARY = "Training image with the modules of Lab 10"

IMAGE_INSTALL:append = " kernel-module-training-beat kernel-module-softdog"
