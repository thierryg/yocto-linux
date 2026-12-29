# Appendix G.4. Answers to the review questions of Part IV

## Chapter 17

1. It builds `foo_2.5`, because layer B has the higher priority and priority comes before the version. Set `PREFERRED_VERSION_foo = "3.0"` in the distro to select the other one.
2. The value from the layer with the higher `BBFILE_PRIORITY`. BitBake applies append files from the lowest to the highest priority, and the last assignment wins. Use `:append` in both files if both options must be present.
3. Put the append file in `dynamic-layers/networking-layer/`, and add this path with `BBFILES_DYNAMIC += "networking-layer:..."`. Do not add the layer to `LAYERDEPENDS`.
4. A product must be able to change its hardware and its policy independently. A layer with both forces the user of the board to take the distro as well, so the script asks you to split it.
5. Add the distro override, for example `do_install:append:acme`. The change then exists only for users who select your distro, and the signatures of the others stay the same.

## Chapter 18

1. Yes. The assignment does not remove the defaults: BitBake appends every entry of `DISTRO_FEATURES_DEFAULTS` that is not in `DISTRO_FEATURES_OPTED_OUT`, and `x11` is one of them.
2. An opt-out prevents a default from being added, but a feature that somebody sets explicitly stays. `:remove` deletes the word wherever it comes from, and no later file can add it again.
3. Poky exists to test the project, so its features and versions can change with each release for reasons that are not yours. It also identifies the device as Poky, and leaves no reviewed place for your own policy. One more reason: its init system differs from the OE-Core default.
4. When another version is not acceptable, for example for a certified component. `REQUIRED_VERSION` stops the build if the version is missing, while `PREFERRED_VERSION` gives a warning and continues with another version.
5. The init system changes from SysVinit to systemd, because the default of OE-Core changed. Set `INIT_MANAGER = "sysvinit"` to keep the old behavior, or plan the migration of your init scripts.

## Chapter 19

1. Check that `bluetooth` is in `COMBINED_FEATURES`. It must be in both `MACHINE_FEATURES` and `DISTRO_FEATURES`; a distro that opts out of it is the usual reason.
2. `MACHINE_ESSENTIAL_EXTRA_RDEPENDS`, or `MACHINE_ESSENTIAL_EXTRA_RRECOMMENDS` if the driver can be built in. The `MACHINE_EXTRA_*` variables only reach images with `packagegroup-base`.
3. Put it in the append file or the recipe of the kernel in the BSP layer, with the override of the SoC family, for example `SRC_URI:append:acme-soc`. `SOC_FAMILY` in the shared include file creates this override.
4. In a kernel where the driver is built in, the package `kernel-module-foo` does not exist, and `do_rootfs` fails. Use the `RRECOMMENDS` variable, which accepts a missing package.
5. The vendor then controls your init system, features, and versions, and you cannot change the SoC without a new policy. Use your own distro with the vendor machine, and find out which settings of the vendor distro the BSP really needs.

## Chapter 20

1. The assignment in `local.conf` comes before the `?=` default of `core-image`, so the default is ignored and the image loses its base packages. Write `IMAGE_INSTALL:append = " strace"` or use `CORE_IMAGE_EXTRA_INSTALL`.
2. A package has an owner, a version, a license, and dependencies, and it appears in the manifest and the SBOM. A hook writes a file that nothing tracks, and that a package can overwrite.
3. One: `do_image_ext4`. Both entries are conversions of the same type, and they run inside that task.
4. The kernel recipe reads the variable, for example to bundle the initramfs. A value in an image recipe is visible in that recipe only.
5. The password is written to a path on `volatile-binds`, such as `/var/lib`, which is in memory. Store it on the data partition, either with the `overlayfs` class for that directory or by changing the path in the configuration of the service.

## Chapter 21

1. `--size` is a minimum, and the partition grows if the content is larger. `--fixed-size` is exact, and the build fails if the content does not fit. Use `--fixed-size` for a slot, because both slots must keep the same size for the life of the product.
2. It can grow to the end of the storage at first boot, and it can absorb the difference between chips of the same nominal size. A partition in the middle cannot do this.
3. The update replaces the modules in the other slot, but the kernel is shared. Either the new modules do not match the old kernel, or the new kernel breaks the old slot and the rollback fails.
4. The file was in your deploy directory from an earlier build. The image does not declare a dependency on the recipe that deploys it. Add `do_image_wic[depends] += "imx-boot:do_deploy"`.
5. The block map does not contain the blocks of the environment, because they are empty in the image. `bmaptool` skips them, so the old content remains. Erase the device first, or give the area real content.

## Chapter 22

1. A fragment is optional: a developer or a CI job chooses it. A setting that every product build needs belongs in the distro, where nobody can forget it.
2. Usually not. Separate jobs with a shared cache are simpler, run in parallel, and fail independently. Multiconfig is useful when one configuration needs the output of the other.
3. It guarantees that `do_deploy` of the firmware has finished in the configuration `mcu` before `do_install` begins. It does not copy the file; the recipe must read it from the deploy directory of that configuration.
4. With a common `TMPDIR`, the configurations would write the same work, stamp, and deploy directories. The results would then depend on the order of the tasks.
5. Build one image, and put the logo in the data partition or in one small package for each customer. If the logo must be in the image, use three image recipes that `require` a common one, not three distros or machines.
