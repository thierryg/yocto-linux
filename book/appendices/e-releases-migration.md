# Appendix E. Release history and migration matrix

This appendix covers the releases from 4.0 to 6.1. The dates come from the [releases page](https://www.yoctoproject.org/development/releases/) of the Yocto Project, read on December 28, 2026. Check the page again before you plan a product, because dates can change.

## Releases

| Release | Codename | First release | Last point release | Status | BitBake |
|---|---|---|---|---|---|
| 4.0 LTS | Kirkstone | April 2022 | 4.0.35, April 2026 | End of life | 2.0 |
| 4.1 | Langdale | October 2022 | 4.1.4, March 2023 | End of life | 2.2 |
| 4.2 | Mickledore | April 2023 | 4.2.4, October 2023 | End of life | 2.4 |
| 4.3 | Nanbield | October 2023 | 4.3.4, March 2024 | End of life | 2.6 |
| 5.0 LTS | Scarthgap | April 2024 | 5.0.22, November 2026 | Until April 2028 | 2.8 |
| 5.1 | Styhead | September 2024 | 5.1.4, March 2025 | End of life | 2.10 |
| 5.2 | Walnascar | April 2025 | 5.2.4, September 2025 | End of life | 2.12 |
| 5.3 | Whinlatter | November 2025 | 5.3.4, April 2026 | End of life | 2.16 |
| 6.0 LTS | Wrynose | April 2026 | 6.0.5, November 2026 | Until April 2030 | 2.18 |
| 6.1 | Blacksail | September 2026 | 6.1.1, November 2026 | Until April 2027 | 2.20 |

Release 6.2, Garburn, is in development. A codename is also the name of the Git branch and the value of `LAYERSERIES_COMPAT`. BitBake uses its version number as the branch name.

## Main components

Versions at the first release, from the release notes:

| Release | Kernel | GCC | glibc | LLVM |
|---|---|---|---|---|
| 5.0 | 6.6 | 13.2 | 2.39 | 18.1 |
| 5.1 | 6.10 | 14.2 | 2.40 | 18.1 |
| 5.2 | 6.12 | 14.2 | 2.41 | 19.1 |
| 5.3 | 6.16 | 15 | 2.42 | 21.1 |
| 6.0 | 6.18 | 15.2 | 2.43 | 22.1 |
| 6.1 | 7.2 | 16.2 | 2.44 | 23.1 |

Point releases update some components. The stable branches of the two LTS releases differ in these recipes:

| Component | 5.0 | 6.0 |
|---|---|---|
| systemd | 255 | 259 |
| BusyBox | 1.36 | 1.37 |
| OpenSSL | 3.5 | 3.5 |
| Python | 3.12 | 3.14 |
| Rust | 1.75 | 1.94 |
| Go | 1.22 | 1.26 |
| U-Boot | 2024.01 | 2026.01 |

The minimum kernel version of the target, `OLDEST_KERNEL`, is 5.15 since 4.3. A device with an older vendor kernel needs a lower value.

## Before 5.0

If you come from Kirkstone, these changes come first:

| Since | Change | Action |
|---|---|---|
| 4.0 | Many variables were renamed, for example `PNBLACKLIST` to `SKIP_RECIPE` | Run `scripts/contrib/convert-variable-renames.py` |
| 4.1 | A missing `file://` source is an error | Add the file, or limit the recipe with `COMPATIBLE_MACHINE` |
| 4.1 | Classes are split into `classes-recipe` and `classes-global` | Use `IMAGE_CLASSES` for image classes, not `INHERIT` |
| 4.2 | Each Rust crate needs a checksum | Run the `update_crates` task |
| 4.2 | Python code of a layer needs `addpylib` | Add the line to `layer.conf` |
| 4.3 | systemd requires the `usrmerge` feature | Use `INIT_MANAGER = "systemd"` |
| 4.3 | 64-bit `time_t` on 32-bit targets changes the ABI | Ask the vendor for binaries built with the new ABI |
| 4.3 | `.rootfs` is part of the image names | Adapt your scripts, or set `IMAGE_NAME_SUFFIX` |
| 5.0 | `CVE_CHECK_IGNORE` is deprecated | Use `CVE_STATUS` |

## Breaking changes from 5.0 to 6.1

The columns show the first release with the change. **E** means that the build stops with an error. **W** means a warning. **S** means that nothing in the build points to the change: test it. [Section 39.4](../part-09-production-maintenance/39-maintenance-migration.md#394-case-study-scarthgap-50-to-wrynose-60) explains how to work through the list.

### Recipes and classes

| Old form | New form | 5.1 | 5.2 | 5.3 | 6.0 | 6.1 |
|---|---|---|---|---|---|---|
| `S = "${WORKDIR}"` | `S = "${UNPACKDIR}"` | E | | | | |
| `${WORKDIR}/<file>` from `SRC_URI` | `${UNPACKDIR}/<file>` | E | | | | |
| `S = "${WORKDIR}/<dir>"` | `S = "${UNPACKDIR}/<dir>"` | | | E | | |
| `S = "${WORKDIR}/git"` | Delete the line | | | E | | |
| Git URL without `branch=` | `branch=` or `nobranch=1` | | E | | | |
| `virtual/${TARGET_PREFIX}gcc` | `virtual/cross-cc` | | E | | | |
| m4 folders found by `autotools` | `EXTRA_AUTORECONF += "-I <dir>"` | | E | | | |
| Units found through `Also=` | List them in `SYSTEMD_SERVICE` or `FILES` | | E | | | |
| `CFLAGS += "..."` for the target only | `TARGET_CFLAGS += "..."` | | | S | | |
| `FOO="bar"` | `FOO = "bar"` | | | W | | |
| `pkg-config` without the class | `inherit pkgconfig` | | | | E | |
| `cvs://`, `bzr://`, `osc://` | Archive on a mirror | | | | E | |
| `npm://`, `npmsw://` | Vendored archive. The fetchers return in 6.1 | | | | E | |
| Escaped characters in `CVE_PRODUCT` | Plain characters | | | | S | |
| `&` and the vertical bar in `LICENSE` | `AND` and `OR` | | | | | W |
| Custom license name | Prefix `LicenseRef-` | | | | | E |
| `LICENSE = "CLOSED"` | `LicenseRef-` and a license text | | | | | W |
| `LICENSE = "PD"` | SPDX name, or `LicenseRef-` and a text | | | | | E |
| `Apache-2.0-with-LLVM-exception` | `Apache-2.0 WITH LLVM-exception` | | | | | W |
| `GROUPMEMS_PARAM` | `USERMOD_PARAM` | | | | | W |
| `oe.utils.all_distro_features()` | `bb.utils.contains()` | | | | | E |

> **Note:** For the license rules of 6.1, the migration guide says that a value that is not a valid SPDX expression is an error, and that the old syntax is still converted with a warning. The border between the two was not tested for this book. The whole 6.1 column comes from that guide, not from a build.

### Distro, machine, and image

| Old form | New form | 5.1 | 5.2 | 5.3 | 6.0 | 6.1 |
|---|---|---|---|---|---|---|
| `VOLATILE_LOG_DIR` | `FILESYSTEM_PERMS_TABLES` | E | | | | |
| `debug-tweaks` | Four separate features | | E | | | |
| `BB_DANGLINGAPPENDS_WARNONLY` | `BBFILES_DYNAMIC`, or correct the append files | | E | | | |
| `BB_CURRENT_MC` equal to `default` | Empty string | | S | | | |
| `UBOOT_ENTRYPOINT = "20008000"` | `"0x20008000"` | | S | | | |
| Predictable network names by default | Feature `pni-names` | | S | | | |
| `KERNEL_IMAGETYPE = "fitImage"` | `kernel-fit-image` and a FIT recipe | | | E | | |
| Firmware without license in `linux-firmware` | Set `REMOVE_UNLICENSED` | | | S | | |
| `DISTRO_FEATURES_BACKFILL_CONSIDERED` | `DISTRO_FEATURES_OPTED_OUT` | | | | E | |
| `DISTRO_FEATURES_DEFAULT` | Delete: defaults are added | | | | E | |
| Default init system SysVinit | systemd, in the default setup | | | | S | |
| `systemd` and `sysvinit` together | Only one | | | | E | |
| `UBOOT_CONFIG[x] = "a,b,c"` | Separate variables with flags | | | | W | |
| `.wks` files in `wic/` | `files/wic/` | | | | E | |
| `WIC_SECTOR_SIZE`, which 5.0 does not have | `--sector-size` in `WIC_CREATE_EXTRA_ARGS` | | | | W | |
| `SDK_TOOLCHAIN_LANGS` | `SDK_FEATURES` | | | | | S |

### Tools and compliance

| Old form | New form | 5.1 | 5.2 | 5.3 | 6.0 | 6.1 |
|---|---|---|---|---|---|---|
| `master` branch of the `poky` repository | `bitbake-setup`, or separate clones | | | S | | |
| `buildpaths` is a warning | It is an error | E | | | | |
| `wic` plugin file with a dash | Underscore | | | E | | |
| `INHERIT += "cve-check"` | Fragment `core/yocto/sbom-cve-check` | | | | E | |
| `INHERIT += "create-spdx-2.2"` | `create-spdx`, SPDX 3.0 | | | | E | |
| Class functions of `kernel` and `utils` | Functions of the `oe` library | | | | | E |
| `linux-kernel-base` class | `kernel-arch` | | | | | E |
| `bb.fetch2` in Python code | `bb.fetch` | | | | | W |

## Host distributions

The list of tested hosts changes with each release. A move to 6.0 often starts with the build servers:

| Release | Host change |
|---|---|
| 5.2 | Ubuntu 20.04 is no longer tested |
| 5.3 | Debian 13 is added. The recommended resources grow to 140 GB of disk and 32 GB of RAM |
| 6.0 | Ubuntu 26.04 is added |
| 6.1 | AlmaLinux 10 and Rocky Linux 10 are added |

## Sources

- [Migration guides and release notes](https://docs.yoctoproject.org/dev/migration-guides/index.html), one page for each release. Read them all, from the release that you leave to the one that you reach.
- `BB_RENAMED_VARIABLES` in `meta/conf/bitbake.conf`: the exact list of names that BitBake refuses.
- [Chapter 39](../part-09-production-maintenance/39-maintenance-migration.md) for the method, and [Lab 18](../../labs/lab-18-migration/README.md) for the practice.
