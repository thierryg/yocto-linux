# Appendix G.5. Answers to the review questions of Part V

## Chapter 23

1. The DRAM does not work when the ROM code runs, and U-Boot does not fit in the internal SRAM. A small first stage initializes the DRAM and then loads the larger programs.
2. TF-A BL31. The kernel starts the other CPUs and resets the board through PSCI calls, and BL31 implements them. Check that BL31 was in the boot image and that the device tree has a `psci` node.
3. Use `u-boot.bin-sd`. This name does not change when `UBOOT_CONFIG_BINARY[sd]` selects another build output. The link `u-boot.bin` points to the build of the last key, here `emmc`, and changes when somebody reorders the list.
4. For all builds, a `.cfg` file in `SRC_URI`, with the override of the machine. For the eMMC build only, `UBOOT_CONFIG_FRAGMENTS[emmc]` with a fragment that is in the `configs/` directory of the U-Boot source tree.
5. The GPT occupies the first 17 KiB of the disk, and the boot code at 8 KiB overwrites its entries. Use an MBR table, or the second location at 128 KiB if the SoC supports it.
6. When the boot needs logic: a choice between two slots with a boot counter, or a device tree that depends on a board ID. An `extlinux.conf` file only describes fixed entries.

## Chapter 24

1. A dependency of the option is not met, or the name is wrong or no longer exists in this version. `do_kernel_configcheck` reports them. It stays silent about an unmet dependency when the option comes from a plain `.cfg` file in `SRC_URI`. Classify the fragment with `kconf hardware` in an `.scc` file.
2. `savedefconfig` writes only the values that differ from the defaults. With a `defconfig` file and no `KCONFIG_MODE`, the class sets all other options to `n` and not to their defaults. Set `KCONFIG_MODE = "--alldefconfig"`.
3. The module needs the headers, configuration, and symbol versions in `kernel-build-artifacts`. The task that fills this directory has no shared state object, so BitBake runs the kernel build that produces them.
4. The variable is visible only in the image recipe, but the package of the module is created in the kernel recipe. Put the line in an append file of the kernel, or in the machine or distro configuration.
5. An initramfs or signature change rebuilds only the FIT image, not the kernel. The kernel recipe also stays the same for machines that do not use a FIT image.
6. The importance of the missing peripheral, and the cost to port or write its driver, compared with the cost of moving 4,000 patches at every update. Compare also the end of life of both versions with the life of the product, and what the vendor supports in writing.

## Chapter 25

1. The recipe depends only on the configured kernel source, so a change runs one short compilation. A patch in the kernel recipe changes the signature of `do_patch`, and the whole kernel recipe runs again.
2. U-Boot, before it starts the kernel. The boot command names a base configuration and one or more overlay configurations of the FIT image, and the signature covers each configuration.
3. First add `earlycon` to the kernel command line and check `console=` and `stdout-path`, to see whether the kernel runs at all. Then check that the bootloader loaded the right device tree at an address that nothing overwrites.
4. Vendor recipes attach settings to the name of the reference machine. Put this name before your own, because the last name in the list is the most specific and must be your machine.
5. The line has no machine override, so it changes the U-Boot recipe of every machine that uses the layer. Use `SRC_URI:append:<machine>`. `yocto-check-layer` reports the changed signatures.

## Chapter 26

1. The value no longer exists in 6.0, and the default of a build without a distro is `systemd`. Write the init system explicitly in your distro: `systemd`, or `sysvinit` to keep the init scripts.
2. The post-install script of the package enables the unit while the image is built, and the image class then applies presets in a mode that can only enable units. Set `SYSTEMD_AUTO_ENABLE:${PN} = "disable"` in an append file of the recipe.
3. The service watchdog detects a program that runs but does no work. The restart limit detects a service that fails repeatedly. The hardware watchdog detects a blocked kernel or a blocked systemd.
4. `useradd` assigned the next free number, and the new release installs packages in another order, so the number now belongs to another account. The files keep the old number. Static UID and GID tables prevent this.
5. systemd recognizes a first boot when `/etc/machine-id` is missing or contains `uninitialized`. OpenEmbedded puts an empty file in the image, which does not count as a first boot.
