# Lab 4 solution: record the CI build ID in the image, not in a recipe.
TRAINING_BUILD_ID ?= "local"

write_build_id() {
    echo "BUILD_ID=${TRAINING_BUILD_ID}" > ${IMAGE_ROOTFS}${sysconfdir}/training-build-id
}
ROOTFS_POSTPROCESS_COMMAND += "write_build_id"
