# Appendix B. Variable reference

This appendix explains about 210 variables, grouped by topic. The "Default or typical value" column shows the OE-Core 6.0 default when the variable has a short one, or else a typical value marked "e.g.". The last column links to the chapter that uses the variable.

To see the real value in your build, and every file that changed it, run:

```bash
bitbake-getvar -r <recipe> <VARIABLE>
```

A name followed by `:${PN}` takes the name of a package as an override.

## Recipe identity and sources

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `PN`, `PV` | Recipe name and version, from the file name | e.g. `busybox`, `1.37.0` | [10.1](../part-03-recipes-packaging/10-recipe-anatomy.md#101-naming-and-versioning-pn-pv-pr-pe-and-git-based-versions) |
| `PR`, `PE` | Recipe revision, and epoch when versions go backwards | `r0`, empty | [10.1](../part-03-recipes-packaging/10-recipe-anatomy.md#101-naming-and-versioning-pn-pv-pr-pe-and-git-based-versions) |
| `BPN`, `BP` | `PN` without prefix or suffix such as `-native`; `${BPN}-${PV}` | - | [10.1](../part-03-recipes-packaging/10-recipe-anatomy.md#101-naming-and-versioning-pn-pv-pr-pe-and-git-based-versions) |
| `SUMMARY` | One-line description | Text | [10.2](../part-03-recipes-packaging/10-recipe-anatomy.md#102-mandatory-metadata-summary-license-lic_files_chksum-and-src_uri) |
| `LICENSE` | License expression | e.g. `MIT` | [32.1](../part-08-security-compliance/32-license-compliance.md#321-license-syntax-lic_files_chksum-and-spdx-expressions) |
| `LIC_FILES_CHKSUM` | Files with the license text, and checksums | e.g. `file://COPYING;md5=...` | [10.2](../part-03-recipes-packaging/10-recipe-anatomy.md#102-mandatory-metadata-summary-license-lic_files_chksum-and-src_uri) |
| `SRC_URI` | Sources, patches, and local files | - | [8.1](../part-02-bitbake-internals/08-fetchers.md#81-src_uri-syntax-parameters-and-checksums) |
| `SRCREV` | Git revision | Full commit hash | [8.3](../part-02-bitbake-internals/08-fetchers.md#83-git-details-srcrev-autorev-tag-shallow-clones-lfs-and-submodules) |
| `AUTOREV` | Value for `SRCREV`: latest revision at parse time | Not for releases | [8.3](../part-02-bitbake-internals/08-fetchers.md#83-git-details-srcrev-autorev-tag-shallow-clones-lfs-and-submodules) |
| `FILESPATH` | Folders searched for `file://` | Set by `base.bbclass` | [10.4](../part-03-recipes-packaging/10-recipe-anatomy.md#104-local-files-and-the-filespath-search-order) |
| `FILESEXTRAPATHS` | Folders added by an append file | e.g. `:prepend := "${THISDIR}/files:"` | [15.6](../part-03-recipes-packaging/15-patches-devtool.md#156-bbappend-best-practices-and-when-a-fork-is-better) |
| `COMPATIBLE_MACHINE` | Regular expression of the accepted machines | e.g. `"(acme-gw4)"` | [24.1](../part-05-bsp-boot/24-linux-kernel.md#241-linux-yocto-compared-with-a-custom-kernel-recipe) |
| `COMPATIBLE_HOST` | Regular expression of the accepted systems | e.g. `".*-linux"` | [12.4](../part-03-recipes-packaging/12-classes.md#124-prebuilt-vendor-binaries-stripping-sonames-and-qa-exceptions) |
| `BBCLASSEXTEND` | Extra variants of the recipe | e.g. `native nativesdk` | [6.5](../part-02-bitbake-internals/06-parsing-datastore.md#65-bbclassextend-and-recipe-variants) |
| `EXTERNALSRC` | Build from a local directory | Path. Set by `devtool` | [8.6](../part-02-bitbake-internals/08-fetchers.md#86-externalsrc-and-its-effect-on-reproducibility) |

## Dependencies and build options

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `DEPENDS` | Recipes needed to build | e.g. `zlib openssl` | [10.5](../part-03-recipes-packaging/10-recipe-anatomy.md#105-build-and-runtime-dependencies) |
| `RDEPENDS:${PN}` | Packages needed at run time | - | [13.3](../part-03-recipes-packaging/13-packaging.md#133-rdepends-rrecommends-rconflicts-rprovides-and-rreplaces) |
| `RRECOMMENDS:${PN}` | Packages installed if they exist | - | [13.3](../part-03-recipes-packaging/13-packaging.md#133-rdepends-rrecommends-rconflicts-rprovides-and-rreplaces) |
| `PROVIDES`, `RPROVIDES:${PN}` | Alternative names, for the build and for run time | - | [7.2](../part-02-bitbake-internals/07-execution-engine.md#72-provider-selection-provides-preferred_provider-preferred_version-and-default_preference) |
| `PACKAGECONFIG` | Enabled optional features | - | [10.6](../part-03-recipes-packaging/10-recipe-anatomy.md#106-packageconfig-designing-optional-features) |
| `EXTRA_OECONF` | Options for `configure` | - | [12.1](../part-03-recipes-packaging/12-classes.md#121-base-autotools-cmake-meson-pkgconfig-and-kernel-module-split) |
| `EXTRA_OECMAKE` | Options for CMake | e.g. `-DBUILD_TESTS=OFF` | [12.1](../part-03-recipes-packaging/12-classes.md#121-base-autotools-cmake-meson-pkgconfig-and-kernel-module-split) |
| `EXTRA_OEMESON` | Options for Meson | - | [12.1](../part-03-recipes-packaging/12-classes.md#121-base-autotools-cmake-meson-pkgconfig-and-kernel-module-split) |
| `EXTRA_OEMAKE` | Options for `make` | Empty | [12.1](../part-03-recipes-packaging/12-classes.md#121-base-autotools-cmake-meson-pkgconfig-and-kernel-module-split) |
| `DEBUG_BUILD` | Use `DEBUG_OPTIMIZATION` instead of `FULL_OPTIMIZATION` | Unset | [28.2](../part-06-application-development/28-debugging-profiling.md#282-remote-debugging-with-gdbserver) |
| `FULL_OPTIMIZATION` | Normal optimization flags | `-O2 ${DEBUG_LEVELFLAG}` | [38.4](../part-09-production-maintenance/38-performance.md#384-footprint-reduction-kernel-libraries-and-packageconfig) |

## Directories

| Variable | Content | Default | Chapter |
|---|---|---|---|
| `TOPDIR` | Build directory | - | [4.1](../part-01-foundations/04-build-directory.md#41-conf-localconf-bblayersconf-siteconf-and-autoconf) |
| `TMPDIR` | Work files and output | `${TOPDIR}/tmp` | [4.2](../part-01-foundations/04-build-directory.md#42-dl_dir-sstate_dir-and-tmpdir) |
| `DL_DIR` | Downloads | `${TOPDIR}/downloads` | [4.2](../part-01-foundations/04-build-directory.md#42-dl_dir-sstate_dir-and-tmpdir) |
| `SSTATE_DIR` | Shared state objects | `${TOPDIR}/sstate-cache` | [4.2](../part-01-foundations/04-build-directory.md#42-dl_dir-sstate_dir-and-tmpdir) |
| `PERSISTENT_DIR` | Databases that survive `tmp/` | `${TOPDIR}/cache` | [4.2](../part-01-foundations/04-build-directory.md#42-dl_dir-sstate_dir-and-tmpdir) |
| `WORKDIR` | Work directory of a recipe | `tmp/work/<arch>/<pn>/<pv>` | [4.3](../part-01-foundations/04-build-directory.md#43-tmpwork-workdir-unpackdir-s-b-d-pkgd-and-temp) |
| `UNPACKDIR` | Unpacked sources | `${WORKDIR}/sources` | [10.3](../part-03-recipes-packaging/10-recipe-anatomy.md#103-s-b-and-unpackdir-after-the-workdir-change) |
| `S` | Source tree | `${UNPACKDIR}/${BP}` | [10.3](../part-03-recipes-packaging/10-recipe-anatomy.md#103-s-b-and-unpackdir-after-the-workdir-change) |
| `B` | Build tree | `${S}`, changed by many classes | [10.3](../part-03-recipes-packaging/10-recipe-anatomy.md#103-s-b-and-unpackdir-after-the-workdir-change) |
| `D` | Staging directory of `do_install` | `${WORKDIR}/image` | [11.3](../part-03-recipes-packaging/11-task-pipeline.md#113-do_install-and-do_populate_sysroot) |
| `T` | Logs and task scripts | `${WORKDIR}/temp` | [28.6](../part-06-application-development/28-debugging-profiling.md#286-debugging-the-build-itself-logs-devshell-and-pydevshell) |
| `PKGD`, `PKGDEST` | Files before and after the split into packages | `package/`, `packages-split/` | [11.4](../part-03-recipes-packaging/11-task-pipeline.md#114-do_package-do_packagedata-do_package_qa-and-do_package_write_) |
| `RECIPE_SYSROOT`, `RECIPE_SYSROOT_NATIVE` | Dependencies of this recipe, for the target and for the build host | In `WORKDIR` | [14.2](../part-03-recipes-packaging/14-sysroots-toolchains.md#142-recipe-specific-sysroots-and-sysroot_dirs) |
| `DEPLOYDIR` | Staging directory of `do_deploy` | `${WORKDIR}/deploy-${PN}` | [12.3](../part-03-recipes-packaging/12-classes.md#123-allarch-nopackages-deploy-and-bin_package) |
| `DEPLOY_DIR` | Packages, images, licenses | `${TMPDIR}/deploy` | [4.4](../part-01-foundations/04-build-directory.md#44-tmpdeploy-tmppkgdata-tmpstamps-and-tmplog) |
| `DEPLOY_DIR_IMAGE` | Images and boot files of a machine | `${DEPLOY_DIR}/images/${MACHINE}` | [4.4](../part-01-foundations/04-build-directory.md#44-tmpdeploy-tmppkgdata-tmpstamps-and-tmplog) |

## Parallelism and host resources

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `BB_NUMBER_THREADS` | Tasks in parallel | Number of CPUs | [7.4](../part-02-bitbake-internals/07-execution-engine.md#74-run-queue-construction-schedulers-and-bb_number_threads) |
| `BB_NUMBER_PARSE_THREADS` | Parser processes | Number of CPUs | [38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate) |
| `PARALLEL_MAKE` | Jobs in one compile task | `-j <CPUs>` | [38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate) |
| `BB_PRESSURE_MAX_CPU`, `BB_PRESSURE_MAX_IO`, `BB_PRESSURE_MAX_MEMORY` | Start no new task above this pressure | Unset. e.g. `20000` | [7.6](../part-02-bitbake-internals/07-execution-engine.md#76-pressure-based-throttling-bb_pressure_max_cpu-bb_pressure_max_io-and-bb_pressure_max_memory) |
| `BB_LOADFACTOR_MAX` | Same with the load average for each CPU | Unset. e.g. `1.5` | [38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate) |
| `BB_TASK_NICE_LEVEL` | Priority of the tasks | Unset | [38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate) |
| `BB_DISKMON_DIRS` | Actions when the disk is low | See `local.conf` | [4.5](../part-01-foundations/04-build-directory.md#45-what-is-safe-to-delete-and-what-each-deletion-costs) |
| `BB_SERVER_TIMEOUT` | Seconds before an idle server stops | e.g. `60` | [7.1](../part-02-bitbake-internals/07-execution-engine.md#71-client-server-cooker-and-worker-processes) |
| `BB_ENV_PASSTHROUGH_ADDITIONS` | Shell variables that BitBake accepts | Names | [7.5](../part-02-bitbake-internals/07-execution-engine.md#75-task-environment-filtered-variables-network-isolation-fakeroot-and-pseudo) |
| `RM_WORK_EXCLUDE` | Recipes that `rm_work` leaves alone | Names | [38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate) |

## Fetching and mirrors

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `PREMIRRORS`, `MIRRORS` | Servers tried before and after the upstream one | Pairs of pattern and URL | [8.2](../part-02-bitbake-internals/08-fetchers.md#82-fetch-order-premirrors-upstream-then-mirrors) |
| `SOURCE_MIRROR_URL` | Mirror used by the class `own-mirrors` | URL | [8.5](../part-02-bitbake-internals/08-fetchers.md#85-offline-builds-bb_no_network-bb_fetch_premirroronly-and-source-mirrors) |
| `BB_GENERATE_MIRROR_TARBALLS` | Pack Git clones so that a mirror can serve them | `0` | [8.5](../part-02-bitbake-internals/08-fetchers.md#85-offline-builds-bb_no_network-bb_fetch_premirroronly-and-source-mirrors) |
| `BB_NO_NETWORK` | Refuse any network access | e.g. `1` | [8.5](../part-02-bitbake-internals/08-fetchers.md#85-offline-builds-bb_no_network-bb_fetch_premirroronly-and-source-mirrors) |
| `BB_FETCH_PREMIRRORONLY` | Use only `PREMIRRORS` and `DL_DIR` | e.g. `1` | [8.5](../part-02-bitbake-internals/08-fetchers.md#85-offline-builds-bb_no_network-bb_fetch_premirroronly-and-source-mirrors) |
| `BB_ALLOWED_NETWORKS` | Hosts that may be contacted | e.g. `*.example.com` | [8.5](../part-02-bitbake-internals/08-fetchers.md#85-offline-builds-bb_no_network-bb_fetch_premirroronly-and-source-mirrors) |
| `BB_STRICT_CHECKSUM` | Error when a checksum is missing | `1` | [8.1](../part-02-bitbake-internals/08-fetchers.md#81-src_uri-syntax-parameters-and-checksums) |
| `BB_GIT_SHALLOW` | Use shallow mirror archives for Git | Unset | [8.3](../part-02-bitbake-internals/08-fetchers.md#83-git-details-srcrev-autorev-tag-shallow-clones-lfs-and-submodules) |

## Shared state and signatures

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `SSTATE_MIRRORS` | Remote shared state | e.g. `file://.* https://.../PATH` | [9.6](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#96-sharing-sstate-through-nfs-http-mirrors-and-cdns) |
| `BB_SIGNATURE_HANDLER` | Algorithm for the signatures | `OEEquivHash` | [9.1](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#91-base-hash-task-hash-and-unified-hash) |
| `BB_HASHSERVE` | Hash equivalence server | `auto`, a local one | [9.4](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#94-hash-equivalence-bb_hashserve-output-hashes-and-early-cutoff) |
| `BB_HASHSERVE_UPSTREAM` | Server that the local one asks | Address | [9.4](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#94-hash-equivalence-bb_hashserve-output-hashes-and-early-cutoff) |
| `BB_HASHSERVE_DB_DIR` | Place of the local database | Unset: `PERSISTENT_DIR` | [4.2](../part-01-foundations/04-build-directory.md#42-dl_dir-sstate_dir-and-tmpdir) |
| `BB_BASEHASH_IGNORE_VARS` | Variables that never enter a signature | Long list | [9.2](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#92-what-enters-a-signature-and-how-to-exclude-variables-correctly) |
| `BB_HASHCONFIG_IGNORE_VARS` | Variables that do not trigger a new parse | Long list | [6.4](../part-02-bitbake-internals/06-parsing-datastore.md#64-parse-cache-and-what-invalidates-it) |

## Layers and BitBake configuration

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `BBLAYERS` | Active layers | In `bblayers.conf` | [4.1](../part-01-foundations/04-build-directory.md#41-conf-localconf-bblayersconf-siteconf-and-autoconf) |
| `BBPATH` | Search path for `conf/` and `classes/` | Extended by each layer | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `BBFILES` | Recipe files | Patterns | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `BBFILE_COLLECTIONS` | Name of the layer | e.g. `acme` | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `BBFILE_PATTERN` | Files that belong to it. Suffix: layer name | e.g. `^${LAYERDIR}/` | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `BBFILE_PRIORITY` | Priority. Suffix: layer name | e.g. `10` | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `LAYERDEPENDS`, `LAYERRECOMMENDS` | Needed and optional layers. Suffix: layer name | e.g. `core` | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `LAYERSERIES_COMPAT` | Supported releases. Suffix: layer name | e.g. `wrynose` | [17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat) |
| `BBFILES_DYNAMIC` | Recipes read only if another layer is present | `<layer>:<pattern>` | [17.3](../part-04-layers-distro-machine-image/17-layer-design.md#173-bbmask-bbfiles_dynamic-and-dynamic-layers) |
| `BBMASK` | Recipe files to ignore | Regular expressions | [17.3](../part-04-layers-distro-machine-image/17-layer-design.md#173-bbmask-bbfiles_dynamic-and-dynamic-layers) |
| `INHERIT` | Classes for all recipes | e.g. `buildhistory` | [5.6](../part-02-bitbake-internals/05-metadata-language.md#56-inherit-inherit_defer-inherit-include-require-and-include_all) |
| `USER_CLASSES` | Same, reserved for the user | Empty | [5.6](../part-02-bitbake-internals/05-metadata-language.md#56-inherit-inherit_defer-inherit-include-require-and-include_all) |
| `OE_FRAGMENTS` | Enabled configuration fragments | Managed by a tool | [22.1](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#221-built-in-and-custom-configuration-fragments-and-bitbake-config-build) |
| `BBMULTICONFIG` | Enabled multiconfigs | e.g. `mcu recovery` | [22.2](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#222-multiconfig-builds-and-mcdepends) |
| `OVERRIDES` | Active overrides, strongest at the end | Computed | [6.3](../part-02-bitbake-internals/06-parsing-datastore.md#63-overrides-resolution-step-by-step) |
| `MACHINEOVERRIDES`, `DISTROOVERRIDES` | Parts of `OVERRIDES` | `${MACHINE}`, `${DISTRO}` | [19.2](../part-04-layers-distro-machine-image/19-machine-configuration.md#192-machine_features-combined_features-and-machineoverrides) |

## Providers and versions

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `PREFERRED_PROVIDER_<name>` | Recipe chosen for a name | e.g. `linux-acme` for `virtual/kernel` | [7.2](../part-02-bitbake-internals/07-execution-engine.md#72-provider-selection-provides-preferred_provider-preferred_version-and-default_preference) |
| `PREFERRED_VERSION_<recipe>` | Version to build | e.g. `6.18%` | [18.4](../part-04-layers-distro-machine-image/18-distro-configuration.md#184-version-pinning-and-preferred-providers) |
| `DEFAULT_PREFERENCE` | Lower or raise a recipe file | `-1` hides a new version | [7.2](../part-02-bitbake-internals/07-execution-engine.md#72-provider-selection-provides-preferred_provider-preferred_version-and-default_preference) |
| `SKIP_RECIPE` | Forbid a recipe. Flag: recipe name | Reason | [18.4](../part-04-layers-distro-machine-image/18-distro-configuration.md#184-version-pinning-and-preferred-providers) |

## Distro

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `DISTRO` | Name of the distro file | `nodistro` | [18.1](../part-04-layers-distro-machine-image/18-distro-configuration.md#181-role-of-a-distro-and-why-poky-is-a-reference-and-not-a-product-base) |
| `DISTRO_NAME`, `DISTRO_VERSION` | Text shown to the user, also in `/etc/os-release` | - | [18.1](../part-04-layers-distro-machine-image/18-distro-configuration.md#181-role-of-a-distro-and-why-poky-is-a-reference-and-not-a-product-base) |
| `DISTRO_FEATURES` | Software features of the product | - | [18.2](../part-04-layers-distro-machine-image/18-distro-configuration.md#182-distro_features-distro_features_defaults-and-distro_features_opted_out) |
| `DISTRO_FEATURES_DEFAULTS` | Features that are added automatically | Includes `ipv4`, `x11`, `ptest` | [18.2](../part-04-layers-distro-machine-image/18-distro-configuration.md#182-distro_features-distro_features_defaults-and-distro_features_opted_out) |
| `DISTRO_FEATURES_OPTED_OUT` | Defaults to refuse | e.g. `x11 wayland` | [18.2](../part-04-layers-distro-machine-image/18-distro-configuration.md#182-distro_features-distro_features_defaults-and-distro_features_opted_out) |
| `REQUIRED_DISTRO_FEATURES` | Features that a recipe needs, with `features_check` | e.g. `systemd` | [18.2](../part-04-layers-distro-machine-image/18-distro-configuration.md#182-distro_features-distro_features_defaults-and-distro_features_opted_out) |
| `INIT_MANAGER` | Init system | `systemd` | [18.3](../part-04-layers-distro-machine-image/18-distro-configuration.md#183-init_manager-c-library-and-package-format) |
| `TCLIBC` | C library | `glibc` | [14.5](../part-03-recipes-packaging/14-sysroots-toolchains.md#145-choosing-the-c-library-glibc-or-musl-and-the-compiler-gcc-or-clang) |
| `TOOLCHAIN` | Compiler | `gcc` or `clang` | [14.5](../part-03-recipes-packaging/14-sysroots-toolchains.md#145-choosing-the-c-library-glibc-or-musl-and-the-compiler-gcc-or-clang) |
| `PACKAGE_CLASSES` | Package format, first one for the images | `package_ipk` | [13.6](../part-03-recipes-packaging/13-packaging.md#136-rpm-ipk-and-deb-back-ends) |
| `FILESYSTEM_PERMS_TABLES` | Tables for permissions and volatile directories | `files/fs-perms.txt ...` | [39.4](../part-09-production-maintenance/39-maintenance-migration.md#394-case-study-scarthgap-50-to-wrynose-60) |

## Machine and tuning

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `MACHINE` | Name of the machine file | e.g. `qemuarm64` | [19.1](../part-04-layers-distro-machine-image/19-machine-configuration.md#191-structure-of-a-machine-conf-file) |
| `MACHINE_FEATURES` | Hardware features | e.g. `wifi usbhost` | [19.2](../part-04-layers-distro-machine-image/19-machine-configuration.md#192-machine_features-combined_features-and-machineoverrides) |
| `MACHINE_FEATURES_DEFAULTS`, `MACHINE_FEATURES_OPTED_OUT` | Defaults, and those to refuse | `rtc qemu-usermode` | [19.2](../part-04-layers-distro-machine-image/19-machine-configuration.md#192-machine_features-combined_features-and-machineoverrides) |
| `COMBINED_FEATURES` | Features in both the distro and the machine | Computed | [19.2](../part-04-layers-distro-machine-image/19-machine-configuration.md#192-machine_features-combined_features-and-machineoverrides) |
| `DEFAULTTUNE` | Name of the CPU tuning | e.g. `cortexa53` | [14.6](../part-03-recipes-packaging/14-sysroots-toolchains.md#146-tune_features-defaulttune-and-package-architectures) |
| `TUNE_FEATURES` | Features of the tuning | Computed | [14.6](../part-03-recipes-packaging/14-sysroots-toolchains.md#146-tune_features-defaulttune-and-package-architectures) |
| `PACKAGE_ARCH` | Architecture of the packages of a recipe | `${TUNE_PKGARCH}`; `${MACHINE_ARCH}` for hardware recipes | [14.6](../part-03-recipes-packaging/14-sysroots-toolchains.md#146-tune_features-defaulttune-and-package-architectures) |
| `MULTILIBS` | Extra library variants | Empty. e.g. `multilib:lib32` | [14.7](../part-03-recipes-packaging/14-sysroots-toolchains.md#147-multilib) |
| `MACHINE_ESSENTIAL_EXTRA_RDEPENDS` | Packages without which the board does not boot | Empty | [19.3](../part-04-layers-distro-machine-image/19-machine-configuration.md#193-machine_essential_extra_rdepends-and-related-variables) |
| `MACHINE_ESSENTIAL_EXTRA_RRECOMMENDS` | Same, optional | Empty | [19.3](../part-04-layers-distro-machine-image/19-machine-configuration.md#193-machine_essential_extra_rdepends-and-related-variables) |
| `MACHINE_EXTRA_RDEPENDS`, `MACHINE_EXTRA_RRECOMMENDS` | Useful packages, not needed to boot | Empty | [19.3](../part-04-layers-distro-machine-image/19-machine-configuration.md#193-machine_essential_extra_rdepends-and-related-variables) |
| `SERIAL_CONSOLES` | Speed and device of the login consoles | e.g. `115200;ttyS0` | [19.1](../part-04-layers-distro-machine-image/19-machine-configuration.md#191-structure-of-a-machine-conf-file) |
| `EXTRA_IMAGEDEPENDS` | Recipes to build with any image | e.g. `virtual/bootloader` | [19.1](../part-04-layers-distro-machine-image/19-machine-configuration.md#191-structure-of-a-machine-conf-file) |

## Kernel and bootloader

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `KERNEL_DEVICETREE` | Device trees to build | e.g. `acme/acme-gw4.dtb` | [25.1](../part-05-bsp-boot/25-device-tree-bring-up.md#251-kernel_devicetree-external-device-trees-and-devicetreebbclass) |
| `KERNEL_IMAGETYPE`, `KERNEL_IMAGETYPES` | Image formats | `zImage`, `bzImage` on x86 | [24.2](../part-05-bsp-boot/24-linux-kernel.md#242-kernelbbclass-kernel-yocto-and-kbuild_defconfig) |
| `KERNEL_CLASSES` | Classes added to `kernel` | `kernel-uimage` | [24.5](../part-05-bsp-boot/24-linux-kernel.md#245-fit-images-with-kernel-fit-image) |
| `KBUILD_DEFCONFIG` | `defconfig` from the kernel tree | e.g. `defconfig` | [24.2](../part-05-bsp-boot/24-linux-kernel.md#242-kernelbbclass-kernel-yocto-and-kbuild_defconfig) |
| `KERNEL_FEATURES` | `.scc` features of the kernel metadata | Paths | [24.3](../part-05-bsp-boot/24-linux-kernel.md#243-configuration-fragments-scc-files-and-do_kernel_configcheck) |
| `KCONF_AUDIT_LEVEL` | Detail of the configuration check | `1` | [24.3](../part-05-bsp-boot/24-linux-kernel.md#243-configuration-fragments-scc-files-and-do_kernel_configcheck) |
| `LINUX_VERSION` | Version of the kernel source | e.g. `6.18.2` | [24.1](../part-05-bsp-boot/24-linux-kernel.md#241-linux-yocto-compared-with-a-custom-kernel-recipe) |
| `KERNEL_MODULE_AUTOLOAD` | Modules to load at boot | Names | [24.4](../part-05-bsp-boot/24-linux-kernel.md#244-out-of-tree-modules-module-packaging-and-autoloading) |
| `KERNEL_MODULE_PROBECONF` | Modules with options in `modprobe.d` | Names | [24.4](../part-05-bsp-boot/24-linux-kernel.md#244-out-of-tree-modules-module-packaging-and-autoloading) |
| `UBOOT_MACHINE` | U-Boot `defconfig`, single configuration | e.g. `acme_gw4_defconfig` | [23.2](../part-05-bsp-boot/23-boot-chain.md#232-u-boot-recipes-uboot_config-flags-uboot_config_fragments-and-environment-handling) |
| `UBOOT_CONFIG` | Several configurations, described with flags | Names | [23.2](../part-05-bsp-boot/23-boot-chain.md#232-u-boot-recipes-uboot_config-flags-uboot_config_fragments-and-environment-handling) |
| `UBOOT_CONFIG_FRAGMENTS` | Fragments of a configuration. Flag: its name | File names | [23.2](../part-05-bsp-boot/23-boot-chain.md#232-u-boot-recipes-uboot_config-flags-uboot_config_fragments-and-environment-handling) |
| `UBOOT_SIGN_ENABLE` | Put the public key in U-Boot and sign the FIT image | `0` | [36.2](../part-08-security-compliance/36-verified-boot.md#362-signed-u-boot-and-fit-images-uefi-secure-boot) |
| `UBOOT_SIGN_KEYDIR`, `UBOOT_SIGN_KEYNAME` | Folder and name of the key | Outside the layers | [36.2](../part-08-security-compliance/36-verified-boot.md#362-signed-u-boot-and-fit-images-uefi-secure-boot) |

## Packages and services

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `PACKAGES` | Packages, filled from left to right | `${PN}-src ${PN}-dbg ... ${PN}` | [13.1](../part-03-recipes-packaging/13-packaging.md#131-packages-files-and-splitting-order) |
| `FILES:${PN}` | Files of a package | Standard directories | [13.1](../part-03-recipes-packaging/13-packaging.md#131-packages-files-and-splitting-order) |
| `CONFFILES:${PN}` | Configuration files kept by an upgrade | Paths | [13.1](../part-03-recipes-packaging/13-packaging.md#131-packages-files-and-splitting-order) |
| `ALLOW_EMPTY:${PN}` | Create the package even without files | `1` | [13.1](../part-03-recipes-packaging/13-packaging.md#131-packages-files-and-splitting-order) |
| `PACKAGE_WRITE_DEPS` | Native tools for the package scripts | Empty | [13.4](../part-03-recipes-packaging/13-packaging.md#134-package-scripts-first-boot-execution-and-read-only-root-filesystems) |
| `PRSERV_HOST` | PR server, for upgrades from a feed | e.g. `localhost:0` | [13.7](../part-03-recipes-packaging/13-packaging.md#137-package-feeds-package_feed_uris-server-setup-signing-and-the-limits-of-upgrades-in-the-field) |
| `PACKAGE_FEED_URIS` | Feed servers written in the image | URL | [13.7](../part-03-recipes-packaging/13-packaging.md#137-package-feeds-package_feed_uris-server-setup-signing-and-the-limits-of-upgrades-in-the-field) |
| `PACKAGE_DEBUG_SPLIT_STYLE` | Layout of the debug files | `debug-with-srcpkg` | [28.1](../part-06-application-development/28-debugging-profiling.md#281-debug-packages--dbg-splitting-and-debuginfod) |
| `SYSTEMD_SERVICE:${PN}` | Units of the package | e.g. `acme.service` | [26.2](../part-05-bsp-boot/26-init-system-integration.md#262-services-sockets-watchdogs-and-presets-in-recipes) |
| `SYSTEMD_AUTO_ENABLE` | Enable the units | `enable` | [26.2](../part-05-bsp-boot/26-init-system-integration.md#262-services-sockets-watchdogs-and-presets-in-recipes) |
| `USERADD_PACKAGES`, `USERADD_PARAM:${PN}` | Packages that create users, and the options of `useradd` | - | [26.4](../part-05-bsp-boot/26-init-system-integration.md#264-users-groups-file-ownership-and-static-ids) |
| `USERADDEXTENSION` | `useradd-staticids` gives fixed user IDs | Empty | [26.4](../part-05-bsp-boot/26-init-system-integration.md#264-users-groups-file-ownership-and-static-ids) |
| `ALTERNATIVE:${PN}` | Commands managed by `update-alternatives` | Names | [12.2](../part-03-recipes-packaging/12-classes.md#122-systemd-useradd-update-alternatives-and-update-rcd) |

## Images

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `IMAGE_INSTALL` | Packages to install | - | [20.1](../part-04-layers-distro-machine-image/20-images-rootfs.md#201-imagebbclass-core-image-and-image_install) |
| `IMAGE_FEATURES` | Named features | e.g. `read-only-rootfs` | [20.2](../part-04-layers-distro-machine-image/20-images-rootfs.md#202-image_features-package-groups-and-extrausers) |
| `EXTRA_IMAGE_FEATURES` | Same, for `local.conf` | Empty | [20.2](../part-04-layers-distro-machine-image/20-images-rootfs.md#202-image_features-package-groups-and-extrausers) |
| `IMAGE_FSTYPES` | Formats | `tar.zst` | [20.5](../part-04-layers-distro-machine-image/20-images-rootfs.md#205-image_fstypes-ext4-squashfs-erofs-ubi-and-archives) |
| `IMAGE_CLASSES` | Classes added to `image` | e.g. `testimage` | [20.6](../part-04-layers-distro-machine-image/20-images-rootfs.md#206-custom-image-types-and-conversions-image_cmd-conversiontypes-and-conversion_cmd) |
| `CONVERSIONTYPES` | Suffixes such as compression | `gz xz zst bmap ...` | [20.6](../part-04-layers-distro-machine-image/20-images-rootfs.md#206-custom-image-types-and-conversions-image_cmd-conversiontypes-and-conversion_cmd) |
| `IMAGE_LINGUAS` | Installed locales | `en-us en-gb`, plus `c` with glibc | [20.9](../part-04-layers-distro-machine-image/20-images-rootfs.md#209-root-filesystem-size-control) |
| `IMAGE_ROOTFS` | Root filesystem being built | `${WORKDIR}/rootfs` | [20.4](../part-04-layers-distro-machine-image/20-images-rootfs.md#204-root-filesystem-construction-package-manager-post-install-scripts-and-post-process-commands) |
| `ROOTFS_POSTPROCESS_COMMAND` | Functions to run after the package installation | Names | [20.4](../part-04-layers-distro-machine-image/20-images-rootfs.md#204-root-filesystem-construction-package-manager-post-install-scripts-and-post-process-commands) |
| `IMAGE_PREPROCESS_COMMAND`, `IMAGE_POSTPROCESS_COMMAND` | Functions to run before and after the image creation | Names | [20.4](../part-04-layers-distro-machine-image/20-images-rootfs.md#204-root-filesystem-construction-package-manager-post-install-scripts-and-post-process-commands) |
| `EXTRA_USERS_PARAMS` | Users and passwords, with `extrausers` | Commands | [20.2](../part-04-layers-distro-machine-image/20-images-rootfs.md#202-image_features-package-groups-and-extrausers) |
| `IMAGE_ROOTFS_SIZE` | Minimum size in KiB | `65536` | [20.9](../part-04-layers-distro-machine-image/20-images-rootfs.md#209-root-filesystem-size-control) |
| `IMAGE_OVERHEAD_FACTOR` | Free space, as a factor | `1.3` | [20.9](../part-04-layers-distro-machine-image/20-images-rootfs.md#209-root-filesystem-size-control) |
| `IMAGE_ROOTFS_EXTRA_SPACE` | Free space added, in KiB | `0` | [20.9](../part-04-layers-distro-machine-image/20-images-rootfs.md#209-root-filesystem-size-control) |
| `IMAGE_ROOTFS_MAXSIZE` | Error above this size | Unset | [20.9](../part-04-layers-distro-machine-image/20-images-rootfs.md#209-root-filesystem-size-control) |
| `BAD_RECOMMENDATIONS` | Recommended packages to leave out | Empty | [38.4](../part-09-production-maintenance/38-performance.md#384-footprint-reduction-kernel-libraries-and-packageconfig) |
| `PACKAGE_EXCLUDE` | Packages to forbid | Empty | [38.4](../part-09-production-maintenance/38-performance.md#384-footprint-reduction-kernel-libraries-and-packageconfig) |
| `INITRAMFS_IMAGE` | Image recipe of the initramfs | Empty | [20.7](../part-04-layers-distro-machine-image/20-images-rootfs.md#207-initramfs-images-and-bundling-with-the-kernel) |
| `INITRAMFS_IMAGE_BUNDLE` | Put it inside the kernel image | Empty | [20.7](../part-04-layers-distro-machine-image/20-images-rootfs.md#207-initramfs-images-and-bundling-with-the-kernel) |
| `INITRAMFS_MAXSIZE` | Limit in KiB | `131072` | [20.7](../part-04-layers-distro-machine-image/20-images-rootfs.md#207-initramfs-images-and-bundling-with-the-kernel) |
| `WKS_FILE` | Kickstart file for `wic` | `${IMAGE_BASENAME}.${MACHINE}.wks` | [21.1](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#211-kickstart-wks-syntax-and-variables-in-wksin-files) |
| `WKS_FILE_DEPENDS` | Recipes that the kickstart file needs | Set by the class | [21.1](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#211-kickstart-wks-syntax-and-variables-in-wksin-files) |
| `WIC_CREATE_EXTRA_ARGS` | Options for `wic create` | e.g. `--sector-size 4096` | [21.3](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#213-fileswic-for-kickstart-files-scriptslibwicpluginssource-for-plugins-and-the-split-of-wic-from-oe-core) |
| `IMAGE_BOOT_FILES` | Files for the boot partition | Names in `DEPLOY_DIR_IMAGE` | [21.2](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#212-source-plugins-rootfs-bootimg_partition-bootimg_efi-and-rawcopy) |

## SDK, tests, and quality

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `SDKMACHINE` | Architecture of the developer's computer | `${BUILD_ARCH}` | [27.1](../part-06-application-development/27-sdk.md#271-standard-sdk-populate_sdk-content-and-customization) |
| `TOOLCHAIN_TARGET_TASK` | Target packages in the SDK | - | [27.3](../part-06-application-development/27-sdk.md#273-toolchain_target_task-toolchain_host_task-and-cmake-or-meson-integration) |
| `TOOLCHAIN_HOST_TASK` | Host tools in the SDK | - | [27.3](../part-06-application-development/27-sdk.md#273-toolchain_target_task-toolchain_host_task-and-cmake-or-meson-integration) |
| `SDKIMAGE_FEATURES` | Development files taken from the image | `dev-pkgs dbg-pkgs src-pkgs` | [27.1](../part-06-application-development/27-sdk.md#271-standard-sdk-populate_sdk-content-and-customization) |
| `SDK_VERSION` | Version in the installer name | `nodistro.0` | [27.4](../part-06-application-development/27-sdk.md#274-sdk-distribution-versioning-and-compatibility-with-target-images) |
| `SDK_EXT_TYPE` | Extensible SDK with or without shared state | `full` or `minimal` | [27.2](../part-06-application-development/27-sdk.md#272-extensible-sdk-and-running-sdk-workflows-directly-from-a-build) |
| `OE_TERMINAL` | Terminal for `devshell` and `menuconfig` | `auto` | [28.6](../part-06-application-development/28-debugging-profiling.md#286-debugging-the-build-itself-logs-devshell-and-pydevshell) |
| `ERROR_QA`, `WARN_QA` | QA checks that stop the task, or only warn | Long list, short list | [29.1](../part-07-quality-ci/29-build-quality.md#291-insanebbclass-error_qa-warn_qa-and-insane_skip-discipline) |
| `INSANE_SKIP:${PN}` | QA checks to skip for a package | e.g. `already-stripped` | [29.1](../part-07-quality-ci/29-build-quality.md#291-insanebbclass-error_qa-warn_qa-and-insane_skip-discipline) |
| `BUILDHISTORY_COMMIT` | Commit the build history to Git | `1` | [29.2](../part-07-quality-ci/29-build-quality.md#292-buildhistory-and-output-comparison-between-builds) |
| `BUILDHISTORY_FEATURES` | Parts to record | `image package sdk` | [29.2](../part-07-quality-ci/29-build-quality.md#292-buildhistory-and-output-comparison-between-builds) |
| `SOURCE_DATE_EPOCH` | Time used instead of the current time | From the sources | [29.3](../part-07-quality-ci/29-build-quality.md#293-reproducible-builds-source_date_epoch-path-remapping-and-diffoscope) |
| `TEST_SUITES` | Test modules to run | Set by the class | [30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware) |
| `TEST_TARGET` | `qemu`, or a controller for hardware | `qemu` | [30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware) |
| `TEST_TARGET_IP` | Address of the hardware | Empty | [30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware) |
| `TEST_QEMUBOOT_TIMEOUT` | Seconds to wait for the login prompt | `1000` | [30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware) |
| `TEST_RUNQEMUPARAMS` | Options for `runqemu` | e.g. `slirp` | [30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware) |

## Licenses, SBOM, and security

| Variable | Meaning | Default or typical value | Chapter |
|---|---|---|---|
| `INCOMPATIBLE_LICENSE` | Licenses to refuse | e.g. `GPL-3.0* LGPL-3.0*` | [32.2](../part-08-security-compliance/32-license-compliance.md#322-incompatible_license-and-its-exceptions-and-license_flags) |
| `INCOMPATIBLE_LICENSE_EXCEPTIONS` | Exceptions | `<package>:<license>` | [32.2](../part-08-security-compliance/32-license-compliance.md#322-incompatible_license-and-its-exceptions-and-license_flags) |
| `LICENSE_FLAGS`, `LICENSE_FLAGS_ACCEPTED` | Extra conditions of a recipe, and those that you accept | e.g. `commercial` | [32.2](../part-08-security-compliance/32-license-compliance.md#322-incompatible_license-and-its-exceptions-and-license_flags) |
| `COPY_LIC_MANIFEST`, `COPY_LIC_DIRS` | Copy the manifest and the texts into the image | e.g. `1` | [32.3](../part-08-security-compliance/32-license-compliance.md#323-license-manifests-and-deploying-license-texts) |
| `LICENSE_CREATE_PACKAGE` | Create a package with the license texts | `0` | [32.3](../part-08-security-compliance/32-license-compliance.md#323-license-manifests-and-deploying-license-texts) |
| `ARCHIVER_MODE` | What `archiver` delivers. Set with flags | e.g. `[src] = "original"` | [32.4](../part-08-security-compliance/32-license-compliance.md#324-source-delivery-with-archiver) |
| `COPYLEFT_LICENSE_INCLUDE` | Licenses selected by the filter | `GPL* LGPL* AGPL*` | [32.4](../part-08-security-compliance/32-license-compliance.md#324-source-delivery-with-archiver) |
| `SPDX_INCLUDE_SOURCES` | List the source files | `0` | [33.3](../part-08-security-compliance/33-sbom.md#333-tuning-content-kernel-configuration-packageconfig-and-package-urls) |
| `SPDX_INCLUDE_KERNEL_CONFIG`, `SPDX_INCLUDE_PACKAGECONFIG` | Record the configuration | `0` | [33.3](../part-08-security-compliance/33-sbom.md#333-tuning-content-kernel-configuration-packageconfig-and-package-urls) |
| `SPDX_NAMESPACE_PREFIX` | Start of the document identifiers | Use your own domain | [33.5](../part-08-security-compliance/33-sbom.md#335-validation-storage-and-delivery-with-each-release) |
| `CVE_PRODUCT` | Name of the product in the CVE data | `${BPN}` | [34.3](../part-08-security-compliance/34-vulnerability-management.md#343-cve_product-cve_status-and-the-vex-class) |
| `CVE_VERSION` | Version to compare | `${PV}` | [34.3](../part-08-security-compliance/34-vulnerability-management.md#343-cve_product-cve_status-and-the-vex-class) |
| `CVE_STATUS` | Decision for a CVE. Flag: its identifier | e.g. `not-applicable-config: ...` | [34.3](../part-08-security-compliance/34-vulnerability-management.md#343-cve_product-cve_status-and-the-vex-class) |
| `CVE_STATUS_GROUPS` | One decision for several CVEs | Names | [34.3](../part-08-security-compliance/34-vulnerability-management.md#343-cve_product-cve_status-and-the-vex-class) |
| `SBOM_CVE_CHECK_EXPORT_VARS` | Report formats | SPDX 3 and `cve-check` JSON | [34.2](../part-08-security-compliance/34-vulnerability-management.md#342-sbom-cve-check-enabled-with-a-configuration-fragment-and-sbom-cve-check-recipe) |
| `SBOM_CVE_CHECK_SHOW_WARNINGS` | Warn for each open CVE | `1` | [34.2](../part-08-security-compliance/34-vulnerability-management.md#342-sbom-cve-check-enabled-with-a-configuration-fragment-and-sbom-cve-check-recipe) |
| `SECURITY_CFLAGS`, `SECURITY_LDFLAGS` | Hardening flags | In `security_flags.inc` | [35.1](../part-08-security-compliance/35-system-hardening.md#351-compiler-and-linker-flags-with-security_flagsinc) |

> **Legacy LTS (5.0):** These names do not exist there: `UNPACKDIR`, `BB_HASHSERVE_DB_DIR`, `DISTRO_FEATURES_DEFAULTS`, `DISTRO_FEATURES_OPTED_OUT`, `MACHINE_FEATURES_DEFAULTS`, `MACHINE_FEATURES_OPTED_OUT`, `OE_FRAGMENTS`, `UBOOT_CONFIG_FRAGMENTS`, and the `SBOM_CVE_CHECK_*` variables. [Appendix E](e-releases-migration.md) gives the old names.
