# Appendix D. Troubleshooting guide

This appendix is sorted by the phase in which the problem appears. The quoted messages come from the sources of OE-Core 6.0, BitBake 2.18, and `wic`; an ellipsis replaces a name or a number. Older releases can use other words.

## Before you search

Three habits solve many problems without a table:

1. **Read the first error, not the last.** Later errors are often consequences. With `bitbake -k`, start with the oldest one.
2. **Open the log.** The console names a file `log.do_<task>` in the `temp/` folder of the recipe. The commands that ran are in `run.do_<task>` next to it.
3. **Ask BitBake for the value.** `bitbake-getvar -r <recipe> <VAR>` shows the value, and each file that changed it.

Do not start with `cleansstate`. It can hide a missing dependency, and the problem returns on another machine ([Section 9.7](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#97-diagnosis-of-unexpected-rebuilds-with-bitbake-diffsigs-bitbake-dumpsig-and--s-printdiff)).

## Host and environment

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `User namespaces are not usable by BitBake, possibly due to AppArmor` | The host restricts unprivileged user namespaces | Ubuntu 24.04 and later do it by default | Add the AppArmor profile of [Section 3.1](../part-01-foundations/03-host-setup-first-build.md#31-host-requirements-supported-distributions-disk-ram-locale-and-user-namespaces) |
| `Your system needs to support the en_US.UTF-8 locale` | The locale is not generated | `locale -a` | Generate it with the tools of the host |
| `Host distribution "..." has not been validated with this version of the build system` | Host not in the tested list. Only a warning | `/etc/os-release` | Use a tested host or a build container ([Section 3.4](../part-01-foundations/03-host-setup-first-build.md#34-containerized-build-hosts-and-why-buildtools-extended-exists)) |
| `Error, TMPDIR has changed location` | The build directory was moved | Compare with `tmp/saved_tmpdir` | Delete `tmp/`. Shared state restores most of it |
| `No new tasks can be executed since the disk space monitor action is "STOPTASKS"!` | Disk nearly full | `df -h`, `BB_DISKMON_DIRS` | Free space. Consider `rm_work` ([Section 4.5](../part-01-foundations/04-build-directory.md#45-what-is-safe-to-delete-and-what-each-deletion-costs)) |
| The compiler stops with `Killed`, or the session disappears | Not enough memory | Kernel log of the host | Reduce `BB_NUMBER_THREADS` and `PARALLEL_MAKE` ([Section 38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate)) |

## Parsing and configuration

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `ParseError ... unparsed line: '...'` | Syntax that a `.conf` file does not accept, or an old operator such as `_append` | The message gives file and line | Use the current syntax ([Section 5.3](../part-02-bitbake-internals/05-metadata-language.md#53-override-syntax-append-prepend-remove-and-conditional-overrides)) |
| `Variable ... has been renamed to ...` | Variable of an older release | File and line in the message | Follow the message, then read [Appendix E](e-releases-migration.md) |
| `variable ... references itself!` | `A = "${A} x"` | `bitbake-getvar` | Use `:append` or `+=` |
| `Could not inherit file classes/....bbclass` | Missing layer, wrong name, or a class in the wrong folder | `bitbake-layers show-layers`, then `find` | Add the layer. Check `classes-recipe` and `classes-global` ([Section 12.5](../part-03-recipes-packaging/12-classes.md#125-writing-a-class-classes-classes-recipe-and-classes-global)) |
| `Layer ... is not compatible with the core layer which only supports these series` | Branches of different releases | `LAYERSERIES_COMPAT` in `layer.conf` | Use the branch of the same release. Do not only edit the variable ([Section 39.3](../part-09-production-maintenance/39-maintenance-migration.md#393-migration-method-inventory-warnings-layer-order-and-validation)) |
| `Layer '...' depends on layer '...', but this layer is not enabled in your configuration` | Missing layer | `LAYERDEPENDS` | `bitbake-layers add-layer` |
| `No recipes in default available for: ....bbappend` | The version in the name of the append file does not exist | `bitbake-layers show-recipes <name>` | Correct the version, or use `%` ([Section 15.6](../part-03-recipes-packaging/15-patches-devtool.md#156-bbappend-best-practices-and-when-a-fork-is-better)) |
| `When reparsing ..., the basehash value changed from ... to ...` | A value changes at each parse, such as the time | `bitbake -S none`, then `bitbake-diffsigs` | Remove the value, or exclude it with `[vardepsexclude]` ([Section 9.2](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#92-what-enters-a-signature-and-how-to-exclude-variables-correctly)) |
| `A builtin fragment '...' is used while MACHINE has already got an assignment` | `MACHINE` is set in a file and by a fragment | `bitbake-config-build list-fragments` | Keep only one of them ([Section 22.1](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#221-built-in-and-custom-configuration-fragments-and-bitbake-config-build)) |

## Providers and dependencies

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `Nothing PROVIDES '...'` | Missing layer, wrong name, or a skipped recipe | Read the lines that follow: they give the reason for a skip | Add the layer, or remove the reason |
| `Nothing RPROVIDES '...'` | A package name in `RDEPENDS` or `IMAGE_INSTALL` does not exist | `oe-pkgdata-util list-pkgs`, `PACKAGES` of the recipe | Use the name of a package, not of a recipe ([Section 10.5](../part-03-recipes-packaging/10-recipe-anatomy.md#105-build-and-runtime-dependencies)) |
| `... was skipped: using DISTRO '...', which is missing required DISTRO_FEATURES: '...'` | The recipe needs a feature that the distro does not have | `bitbake-getvar DISTRO_FEATURES` | Add the feature, or remove the recipe ([Section 18.2](../part-04-layers-distro-machine-image/18-distro-configuration.md#182-distro_features-distro_features_defaults-and-distro_features_opted_out)) |
| `... was skipped: Has a restricted license '...' which is not listed in your LICENSE_FLAGS_ACCEPTED` | Extra conditions in the license | `LICENSE_FLAGS` of the recipe | Read the terms, then accept the flag ([Section 32.2](../part-08-security-compliance/32-license-compliance.md#322-incompatible_license-and-its-exceptions-and-license_flags)) |
| `... was skipped: it has incompatible license(s): ...` | `INCOMPATIBLE_LICENSE` refuses it | `bitbake -g`, then `oe-depends-dot -w` | Remove what needs it, or add an exception for one package ([Section 32.2](../part-08-security-compliance/32-license-compliance.md#322-incompatible_license-and-its-exceptions-and-license_flags)) |
| `... unbuildable tasks were found` | Dependency loop | The message prints the loop | Remove one dependency, often a wrong `[depends]` flag |
| `Multiconfig '...' is referenced in multiconfig dependency '...' but not enabled in BBMULTICONFIG?` | `mcdepends` names an unknown configuration | `bitbake-getvar BBMULTICONFIG` | Add the configuration ([Section 22.2](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#222-multiconfig-builds-and-mcdepends)) |

## Fetching and unpacking

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `Unable to fetch URL from any source` | Network, moved archive, or wrong credentials | Read each attempt in `log.do_fetch` | Correct the URL. Set up a source mirror ([Section 8.5](../part-02-bitbake-internals/08-fetchers.md#85-offline-builds-bb_no_network-bb_fetch_premirroronly-and-source-mirrors)) |
| `Checksum mismatch!` | The file changed upstream, or a server returned an HTML page | Open the file in `DL_DIR` | Find out why before you update the checksum |
| `The url does not set any branch parameter or set nobranch=1` | `branch=` is mandatory since 5.2 | `SRC_URI` | Add `branch=` ([Section 8.3](../part-02-bitbake-internals/08-fetchers.md#83-git-details-srcrev-autorev-tag-shallow-clones-lfs-and-submodules)) |
| `Unable to find revision ... in branch ... even from upstream` | The commit is in another branch, or history was rewritten | `git branch -r --contains <commit>` | Correct `branch=` or `SRCREV` |
| `The npm fetcher has been disabled` | `npm://` in 6.0 | `SRC_URI` | Use a vendored archive ([Section 16.4](../part-03-recipes-packaging/16-language-ecosystems.md#164-nodejs-vendoring-options-on-60-where-the-npm-fetchers-are-disabled-and-their-return-in-61)) |
| `Unable to get checksum for ... SRC_URI entry ...: file could not be found` | A `file://` source is not in the search path | The message prints the paths | Add the file, or set `FILESEXTRAPATHS` in the append file ([Section 10.4](../part-03-recipes-packaging/10-recipe-anatomy.md#104-local-files-and-the-filespath-search-order)) |
| `S should be set relative to UNPACKDIR` | `S` uses `WORKDIR` | Recipe for a release before 5.3 | Set `S` from `UNPACKDIR` ([Section 10.3](../part-03-recipes-packaging/10-recipe-anatomy.md#103-s-b-and-unpackdir-after-the-workdir-change)) |
| `Recipes that set S = "${WORKDIR}/git" ... should remove that assignment` | Same, with a Git source | Same | Delete the line ([Section 39.4](../part-09-production-maintenance/39-maintenance-migration.md#394-case-study-scarthgap-50-to-wrynose-60)) |

## Patch, configure, and compile

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `Fuzz detected` | A patch applies at a shifted position | `log.do_patch` | Refresh it with `devtool` ([Section 15.5](../part-03-recipes-packaging/15-patches-devtool.md#155-patch-conflicts-and-fuzz-and-where-quilt-still-helps)) |
| `Malformed Upstream-Status in patch` | Wrong or missing header | The message names the patch | Correct the header ([Section 15.4](../part-03-recipes-packaging/15-patches-devtool.md#154-patch-hygiene-upstream-status-sign-off-and-cve-tags)) |
| A header or a library is not found, but the package exists | Missing `DEPENDS` | Look in `recipe-sysroot/` of the recipe | Add the recipe to `DEPENDS` ([Section 14.2](../part-03-recipes-packaging/14-sysroots-toolchains.md#142-recipe-specific-sysroots-and-sysroot_dirs)) |
| `Could not resolve host` in `do_compile` | The build system downloads files, and tasks have no network | Name of the task in the message | Declare the sources in `SRC_URI`. Do not enable the network ([Section 7.5](../part-02-bitbake-internals/07-execution-engine.md#75-task-environment-filtered-variables-network-isolation-fakeroot-and-pseudo)) |
| The build fails only sometimes | Race between parallel jobs | Build again with `PARALLEL_MAKE = ""` | Correct the Makefile. Keep the setting only as a workaround |
| `LIC_FILES_CHKSUM points to an invalid file` | The license file was moved | List the source tree | Correct the path, and read the new text ([Section 32.1](../part-08-security-compliance/32-license-compliance.md#321-license-syntax-lic_files_chksum-and-spdx-expressions)) |

## Install, package, and QA

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `Files/directories were installed but not shipped in any package` | A file matches no `FILES` | The message lists the files | Complete `FILES`, or do not install them ([Section 13.1](../part-03-recipes-packaging/13-packaging.md#131-packages-files-and-splitting-order)) |
| `... requires ..., but no providers found in RDEPENDS:...?` | A script or a binary needs a file of another package | The message names both | Add the package to `RDEPENDS` ([Section 13.3](../part-03-recipes-packaging/13-packaging.md#133-rdepends-rrecommends-rconflicts-rprovides-and-rreplaces)) |
| `File '...' from ... was already stripped` | The Makefile strips the binary | `install -s` or `strip` in the Makefile | Disable it. For a vendor binary, use `INSANE_SKIP` ([Section 12.4](../part-03-recipes-packaging/12-classes.md#124-prebuilt-vendor-binaries-stripping-sonames-and-qa-exceptions)) |
| `... doesn't have GNU_HASH (didn't pass LDFLAGS?)` | The Makefile ignores `LDFLAGS` | `log.do_compile` | Pass the flags with `EXTRA_OEMAKE` or a patch |
| `File ... in package ... contains reference to TMPDIR` | A build path is in the output | `strings` on the file | Remove the path. It breaks reproducibility ([Section 29.3](../part-07-quality-ci/29-build-quality.md#293-reproducible-builds-source_date_epoch-path-remapping-and-diffoscope)) |
| `Didn't find service unit '...', specified in SYSTEMD_SERVICE` | Unit not installed, or another name | Look in `image/` of the recipe | Install it in `${systemd_system_unitdir}` ([Section 26.2](../part-05-bsp-boot/26-init-system-integration.md#262-services-sockets-watchdogs-and-presets-in-recipes)) |
| `Recipe ... is trying to install files into a shared area when those files already exist` | Two recipes deploy the same file | The message lists the owners | Rename the file, or build only one of the recipes |
| `pseudo` aborts, with `path mismatch` in `pseudo.log` | A file was changed outside `pseudo` | `${WORKDIR}/pseudo/pseudo.log` | Find the task that touches it. Clean the recipe ([Section 7.5](../part-02-bitbake-internals/07-execution-engine.md#75-task-environment-filtered-variables-network-isolation-fakeroot-and-pseudo)) |

## Images

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `'...' in IMAGE_FEATURES is not a valid image feature` | Old or wrong name, such as `debug-tweaks` | The message lists the valid ones | Use the separate features ([Section 20.2](../part-04-layers-distro-machine-image/20-images-rootfs.md#202-image_features-package-groups-and-extrausers)) |
| `Postinstall scriptlets of ... have failed` | A package script does not work on the build host | `log.do_rootfs` | Correct it, or use `pkg_postinst_ontarget` ([Section 13.4](../part-03-recipes-packaging/13-packaging.md#134-package-scripts-first-boot-execution-and-read-only-root-filesystems)) |
| `The following packages could not be configured offline and rootfs is read-only` | A first-boot script in a read-only image | The message lists the packages | Do the work at build time ([Section 13.4](../part-03-recipes-packaging/13-packaging.md#134-package-scripts-first-boot-execution-and-read-only-root-filesystems)) |
| `The rootfs size ...(K) exceeds IMAGE_ROOTFS_MAXSIZE` | The image grew | `buildhistory-diff` | Remove the new content, or change the limit ([Section 20.9](../part-04-layers-distro-machine-image/20-images-rootfs.md#209-root-filesystem-size-control)) |
| `No IMAGE_CMD defined for IMAGE_FSTYPES entry '...'` | Unknown type, or a missing class | `IMAGE_CLASSES` | Add the class ([Section 20.6](../part-04-layers-distro-machine-image/20-images-rootfs.md#206-custom-image-types-and-conversions-image_cmd-conversiontypes-and-conversion_cmd)) |
| `No kickstart files from WKS_FILES were found` | Wrong name, or the file is not in `files/wic/` | `bitbake-getvar -r <image> WKS_FILES` | Move the file ([Section 21.3](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#213-fileswic-for-kickstart-files-scriptslibwicpluginssource-for-plugins-and-the-split-of-wic-from-oe-core)) |
| `Actual rootfs size ... is larger than allowed size` | The content does not fit in a partition of fixed size | `wic` log | Enlarge the partition, or reduce the image ([Section 21.4](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#214-ab-partitioning-data-partitions-and-alignment-for-emmc)) |

## Kernel and bootloader

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `[kernel config]: specified values did not make it into the kernel's final configuration` | An option has a missing dependency, or does not exist in this version | `menuconfig`, search for the option | Add the dependency to the fragment ([Section 24.3](../part-05-bsp-boot/24-linux-kernel.md#243-configuration-fragments-scc-files-and-do_kernel_configcheck)) |
| `Package Version (...) does not match of kernel being built (...)` | `LINUX_VERSION` was not updated with `SRCREV` | `Makefile` of the kernel | Update the variable ([Section 24.1](../part-05-bsp-boot/24-linux-kernel.md#241-linux-yocto-compared-with-a-custom-kernel-recipe)) |
| `fitImage is no longer supported as a KERNEL_IMAGETYPE(S)` | Machine file for 5.2 or older | `KERNEL_IMAGETYPE` | Create a FIT recipe ([Section 24.5](../part-05-bsp-boot/24-linux-kernel.md#245-fit-images-with-kernel-fit-image)) |
| `Either UBOOT_MACHINE or UBOOT_CONFIG must be set` | The machine file does not select a U-Boot configuration | `bitbake-getvar -r u-boot UBOOT_MACHINE` | Set one of them ([Section 23.2](../part-05-bsp-boot/23-boot-chain.md#232-u-boot-recipes-uboot_config-flags-uboot_config_fragments-and-environment-handling)) |

## Shared state and rebuilds

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| Everything is rebuilt after a small change | The change enters a signature near the root of the graph | `bitbake -S printdiff <target>` | Exclude the variable, or accept the cost ([Section 9.7](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#97-diagnosis-of-unexpected-rebuilds-with-bitbake-diffsigs-bitbake-dumpsig-and--s-printdiff)) |
| The mirror is configured, but nothing is restored | Different signatures, or no access | `Sstate summary` line of the console | Compare the signatures of the two builds ([Section 9.6](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#96-sharing-sstate-through-nfs-http-mirrors-and-cdns)) |
| The change has no effect on the target | Old package on the device, or another recipe provides the file | `oe-pkgdata-util find-path`, version on the device | Deploy the right package |

## Target, tests, and SDK

| Symptom | Cause | Diagnosis | Fix |
|---|---|---|---|
| `When TEST_TARGET is 'qemu', IMAGE_FEATURES need to include '...'` | The tests need a login without password | `IMAGE_FEATURES` | Test a development image ([Section 30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware)) |
| `Your environment is misconfigured, you probably need to 'unset LD_LIBRARY_PATH'` | Setting of the developer's shell | `env` | Unset it before you load the SDK ([Section 27.1](../part-06-application-development/27-sdk.md#271-standard-sdk-populate_sdk-content-and-customization)) |
| `Loading of module with unavailable key is rejected` | Module not signed with the key of this kernel | `modinfo` | Sign it with the right key ([Section 35.6](../part-08-security-compliance/35-system-hardening.md#356-kernel-hardening-options-and-module-signing)) |
| A service does not start only in the production image | The sandbox or the read-only root refuses an access | `systemctl status`, `journalctl -u` | Declare the writable path in the unit ([Section 35.4](../part-08-security-compliance/35-system-hardening.md#354-service-sandboxing-with-systemd)) |
