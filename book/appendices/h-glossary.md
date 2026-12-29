# Appendix H. Glossary

The definitions describe the meaning in this book. The link gives the place where the term is explained.

## A to B

| Term | Definition |
|---|---|
| **A/B update** | Update method with two copies of the system. The device runs from one and writes the other ([Section 37.1](../part-08-security-compliance/37-ota-updates.md#371-update-models-ab-images-delta-updates-file-trees-containers-and-packages)) |
| **ABI** | Application Binary Interface: the rules that let compiled programs and libraries work together |
| **Anonymous Python** | Python function without a name in a recipe or class. BitBake runs it at the end of parsing ([Section 5.5](../part-02-bitbake-internals/05-metadata-language.md#55-shell-functions-python-functions-and-anonymous-python)) |
| **Append file** | `.bbappend` file that changes a recipe of another layer ([Section 15.6](../part-03-recipes-packaging/15-patches-devtool.md#156-bbappend-best-practices-and-when-a-fork-is-better)) |
| **Autobuilder** | Build farm of the Yocto Project. It tests changes and releases ([Section 2.3](../part-01-foundations/02-architecture-ecosystem.md#23-governance-contribution-flow-and-the-autobuilder)) |
| **Base hash** | Hash of a task and of the variables that it uses, without its dependencies ([Section 9.1](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#91-base-hash-task-hash-and-unified-hash)) |
| **BitBake** | Program that reads metadata and runs tasks ([Section 2.1](../part-01-foundations/02-architecture-ecosystem.md#21-yocto-project-openembedded-oe-core-bitbake-and-poky-who-does-what)) |
| **Block map** | File that lists the used blocks of an image, so that a tool can skip the empty ones ([Section 21.5](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#215-block-maps-and-fast-flashing-with-bmaptool)) |
| **BSP** | Board Support Package: everything specific to a board, usually as a layer ([Section 25.5](../part-05-bsp-boot/25-device-tree-bring-up.md#255-creating-a-bsp-layer-for-a-custom-board)) |
| **Build host** | Machine that runs BitBake |
| **Build history** | Git repository with a description of packages and images after each build ([Section 29.2](../part-07-quality-ci/29-build-quality.md#292-buildhistory-and-output-comparison-between-builds)) |
| **Buildtools** | Archive with recent host tools, for old distributions ([Section 3.4](../part-01-foundations/03-host-setup-first-build.md#34-containerized-build-hosts-and-why-buildtools-extended-exists)) |
| **Bundle** | Signed file that contains an update ([Section 37.3](../part-08-security-compliance/37-ota-updates.md#373-integration-bundles-signatures-bootloader-handshake-and-rollback)) |

## C to D

| Term | Definition |
|---|---|
| **Canadian cross** | Build of a compiler on one machine, to run on a second, for a third. Used for the SDK ([Section 14.3](../part-03-recipes-packaging/14-sysroots-toolchains.md#143-native-cross-cross-canadian-and-nativesdk)) |
| **Chain of trust** | Sequence in which each boot stage verifies the next one ([Section 36.1](../part-08-security-compliance/36-verified-boot.md#361-chain-of-trust-from-rom-fuses-to-the-root-filesystem)) |
| **Class** | `.bbclass` file with logic shared by recipes ([Section 12.5](../part-03-recipes-packaging/12-classes.md#125-writing-a-class-classes-classes-recipe-and-classes-global)) |
| **Codename** | Name of a release, such as Wrynose. Also the name of its Git branch ([Section 2.4](../part-01-foundations/02-architecture-ecosystem.md#24-release-cadence-codenames-point-releases-and-lts-policy)) |
| **Conversion** | Step that transforms an image file, such as a compression ([Section 20.6](../part-04-layers-distro-machine-image/20-images-rootfs.md#206-custom-image-types-and-conversions-image_cmd-conversiontypes-and-conversion_cmd)) |
| **Cooker** | Part of the BitBake server that parses and plans ([Section 7.1](../part-02-bitbake-internals/07-execution-engine.md#71-client-server-cooker-and-worker-processes)) |
| **CPE** | Structured name of a product, used to match it with CVE entries ([Section 34.1](../part-08-security-compliance/34-vulnerability-management.md#341-cve-cvss-cpe-and-vex)) |
| **CRA** | Cyber Resilience Act, an EU regulation for products with digital elements ([Section 34.6](../part-08-security-compliance/34-vulnerability-management.md#346-eu-cyber-resilience-act-effect-on-a-yocto-based-product)) |
| **Cross compiler** | Compiler that runs on the build host and produces code for the target ([Section 14.4](../part-03-recipes-packaging/14-sysroots-toolchains.md#144-toolchain-bootstrap-binutils-gcc-and-the-c-library)) |
| **CVE** | Public identifier of a vulnerability ([Section 34.1](../part-08-security-compliance/34-vulnerability-management.md#341-cve-cvss-cpe-and-vex)) |
| **CVSS** | Score for the severity of a vulnerability ([Section 34.1](../part-08-security-compliance/34-vulnerability-management.md#341-cve-cvss-cpe-and-vex)) |
| **Datastore** | Object that holds all variables and flags. It is `d` in Python code ([Section 6.2](../part-02-bitbake-internals/06-parsing-datastore.md#62-datasmart-copy-on-write-storage-lazy-expansion-and-flags)) |
| **Delta update** | Update that transfers only the differences ([Section 37.1](../part-08-security-compliance/37-ota-updates.md#371-update-models-ab-images-delta-updates-file-trees-containers-and-packages)) |
| **Deploy directory** | `tmp/deploy/`, with images, packages, and licenses ([Section 4.4](../part-01-foundations/04-build-directory.md#44-tmpdeploy-tmppkgdata-tmpstamps-and-tmplog)) |
| **Device tree** | Description of the hardware that the bootloader gives to the kernel ([Section 25.1](../part-05-bsp-boot/25-device-tree-bring-up.md#251-kernel_devicetree-external-device-trees-and-devicetreebbclass)) |
| **Distro** | Policy of a product: features, init system, C library, versions ([Section 18.1](../part-04-layers-distro-machine-image/18-distro-configuration.md#181-role-of-a-distro-and-why-poky-is-a-reference-and-not-a-product-base)) |
| **dm-verity** | Kernel function that verifies each block of a read-only partition when it is read ([Section 36.3](../part-08-security-compliance/36-verified-boot.md#363-dm-verity-for-the-root-filesystem)) |
| **Dynamic layer** | Part of a layer that is active only if another layer is present ([Section 17.3](../part-04-layers-distro-machine-image/17-layer-design.md#173-bbmask-bbfiles_dynamic-and-dynamic-layers)) |

## E to H

| Term | Definition |
|---|---|
| **EROFS** | Compressed, read-only filesystem of the Linux kernel ([Section 20.5](../part-04-layers-distro-machine-image/20-images-rootfs.md#205-image_fstypes-ext4-squashfs-erofs-ubi-and-archives)) |
| **eSDK** | Extensible SDK. It includes `devtool` and a build environment ([Section 27.2](../part-06-application-development/27-sdk.md#272-extensible-sdk-and-running-sdk-workflows-directly-from-a-build)) |
| **Fetcher** | BitBake module that downloads one type of source, such as Git ([Section 8.1](../part-02-bitbake-internals/08-fetchers.md#81-src_uri-syntax-parameters-and-checksums)) |
| **FIT image** | Flattened Image Tree: one file with kernels, device trees, and signatures ([Section 24.5](../part-05-bsp-boot/24-linux-kernel.md#245-fit-images-with-kernel-fit-image)) |
| **Flag** | Attribute of a variable or of a task, written in square brackets ([Section 5.4](../part-02-bitbake-internals/05-metadata-language.md#54-variable-flags-and-inline-python)) |
| **Fragment, configuration** | Small `.conf` file that a command can enable ([Section 22.1](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#221-built-in-and-custom-configuration-fragments-and-bitbake-config-build)) |
| **Fragment, kernel** | `.cfg` file with a few kernel options ([Section 24.3](../part-05-bsp-boot/24-linux-kernel.md#243-configuration-fragments-scc-files-and-do_kernel_configcheck)) |
| **Hash equivalence** | Mechanism that treats two tasks as equal when their output is equal ([Section 9.4](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#94-hash-equivalence-bb_hashserve-output-hashes-and-early-cutoff)) |
| **HSM** | Hardware Security Module: device that uses a key without revealing it ([Section 36.5](../part-08-security-compliance/36-verified-boot.md#365-key-management-hsms-development-keys-production-keys-and-rotation)) |

## I to L

| Term | Definition |
|---|---|
| **Image recipe** | Recipe that creates a root filesystem and disk images ([Section 20.1](../part-04-layers-distro-machine-image/20-images-rootfs.md#201-imagebbclass-core-image-and-image_install)) |
| **Initramfs** | Small root filesystem in memory, used before the real one ([Section 20.7](../part-04-layers-distro-machine-image/20-images-rootfs.md#207-initramfs-images-and-bundling-with-the-kernel)) |
| **IPK** | Package format of `opkg`. It is the default in OE-Core ([Section 13.6](../part-03-recipes-packaging/13-packaging.md#136-rpm-ipk-and-deb-back-ends)) |
| **kas** | Tool that clones layers and writes the configuration from a YAML file ([Section 3.3](../part-01-foundations/03-host-setup-first-build.md#33-alternatives-manual-clones-kas-repo-and-git-submodules)) |
| **Kickstart file** | `.wks` file that describes the partitions for `wic` ([Section 21.1](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#211-kickstart-wks-syntax-and-variables-in-wksin-files)) |
| **Layer** | Directory of metadata with its own `layer.conf` ([Section 17.1](../part-04-layers-distro-machine-image/17-layer-design.md#171-layerconf-bbfile_collections-bbfile_priority-layerdepends-and-layerseries_compat)) |
| **Layer Index** | Website with a list of public layers ([Section 2.5](../part-01-foundations/02-architecture-ecosystem.md#25-layer-ecosystem-layer-index-meta-openembedded-vendor-bsp-layers-and-the-yocto-project-compatible-program)) |
| **Lazy expansion** | BitBake replaces `${VAR}` when the value is used, not when it is assigned ([Section 6.2](../part-02-bitbake-internals/06-parsing-datastore.md#62-datasmart-copy-on-write-storage-lazy-expansion-and-flags)) |
| **LTS** | Long-Term Support release. 5.0 and 6.0 are LTS releases ([Section 2.4](../part-01-foundations/02-architecture-ecosystem.md#24-release-cadence-codenames-point-releases-and-lts-policy)) |

## M to O

| Term | Definition |
|---|---|
| **Machine** | Description of the hardware in `conf/machine/` ([Section 19.1](../part-04-layers-distro-machine-image/19-machine-configuration.md#191-structure-of-a-machine-conf-file)) |
| **Metadata** | Recipes, classes, and configuration files ([Section 2.2](../part-01-foundations/02-architecture-ecosystem.md#22-the-metadata-model-recipes-classes-configuration-and-layers)) |
| **Mirror** | Server that has a copy of the sources or of the shared state ([Section 8.2](../part-02-bitbake-internals/08-fetchers.md#82-fetch-order-premirrors-upstream-then-mirrors)) |
| **Multiconfig** | Several configurations in one build, for example for two processors ([Section 22.2](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#222-multiconfig-builds-and-mcdepends)) |
| **Multilib** | Libraries for two ABIs in the same image ([Section 14.7](../part-03-recipes-packaging/14-sysroots-toolchains.md#147-multilib)) |
| **native** | Variant of a recipe that runs on the build host ([Section 14.3](../part-03-recipes-packaging/14-sysroots-toolchains.md#143-native-cross-cross-canadian-and-nativesdk)) |
| **nativesdk** | Variant of a recipe that runs on the developer's machine, inside the SDK ([Section 14.3](../part-03-recipes-packaging/14-sysroots-toolchains.md#143-native-cross-cross-canadian-and-nativesdk)) |
| **OE-Core** | OpenEmbedded-Core, the base layer with the essential recipes and classes ([Section 2.1](../part-01-foundations/02-architecture-ecosystem.md#21-yocto-project-openembedded-oe-core-bitbake-and-poky-who-does-what)) |
| **OEQA** | Python framework for the tests of images, SDKs, and the build system ([Section 30.3](../part-07-quality-ci/30-automated-testing.md#303-the-oeqa-framework-test-cases-targets-and-dependencies)) |
| **OP-TEE** | Open source secure environment for Arm TrustZone ([Section 23.1](../part-05-bsp-boot/23-boot-chain.md#231-rom-code-spl-tf-a-op-tee-and-u-boot-on-arm-uefi-on-x86)) |
| **OTA** | Over The Air: update through a network ([Section 37.1](../part-08-security-compliance/37-ota-updates.md#371-update-models-ab-images-delta-updates-file-trees-containers-and-packages)) |
| **Override** | Name that selects a conditional value of a variable ([Section 6.3](../part-02-bitbake-internals/06-parsing-datastore.md#63-overrides-resolution-step-by-step)) |

## P to R

| Term | Definition |
|---|---|
| **Package** | Installable unit that a recipe creates. One recipe usually creates several ([Section 13.1](../part-03-recipes-packaging/13-packaging.md#131-packages-files-and-splitting-order)) |
| **Package feed** | Server from which a device installs packages ([Section 13.7](../part-03-recipes-packaging/13-packaging.md#137-package-feeds-package_feed_uris-server-setup-signing-and-the-limits-of-upgrades-in-the-field)) |
| **Package group** | Recipe that only lists other packages ([Section 20.2](../part-04-layers-distro-machine-image/20-images-rootfs.md#202-image_features-package-groups-and-extrausers)) |
| **Point release** | Update of a stable release with fixes, such as 6.0.5 ([Section 39.1](../part-09-production-maintenance/39-maintenance-migration.md#391-update-policy-point-releases-lts-changes-and-support-windows)) |
| **Poky** | Reference distro, used to test the project ([Section 18.1](../part-04-layers-distro-machine-image/18-distro-configuration.md#181-role-of-a-distro-and-why-poky-is-a-reference-and-not-a-product-base)) |
| **PR server** | Service that increases package revisions, so that a feed can offer upgrades ([Section 13.7](../part-03-recipes-packaging/13-packaging.md#137-package-feeds-package_feed_uris-server-setup-signing-and-the-limits-of-upgrades-in-the-field)) |
| **Pressure** | Kernel measure of the time that tasks wait for CPU, memory, or disk ([Section 7.6](../part-02-bitbake-internals/07-execution-engine.md#76-pressure-based-throttling-bb_pressure_max_cpu-bb_pressure_max_io-and-bb_pressure_max_memory)) |
| **Provider** | Recipe that satisfies a name, for example `virtual/kernel` ([Section 7.2](../part-02-bitbake-internals/07-execution-engine.md#72-provider-selection-provides-preferred_provider-preferred_version-and-default_preference)) |
| **Pseudo** | Tool that simulates root permissions for a task ([Section 7.5](../part-02-bitbake-internals/07-execution-engine.md#75-task-environment-filtered-variables-network-isolation-fakeroot-and-pseudo)) |
| **ptest** | Package with the upstream tests of a program, to run on the target ([Section 30.1](../part-07-quality-ci/30-automated-testing.md#301-ptest-writing-packaging-and-running)) |
| **RAUC** | Update client that installs signed bundles ([Section 37.2](../part-08-security-compliance/37-ota-updates.md#372-rauc-swupdate-mender-and-ostree-comparison-criteria)) |
| **Recipe** | `.bb` file that describes how to build one component ([Section 10.1](../part-03-recipes-packaging/10-recipe-anatomy.md#101-naming-and-versioning-pn-pv-pr-pe-and-git-based-versions)) |
| **Reproducible build** | Build that gives identical bits from the same sources ([Section 29.3](../part-07-quality-ci/29-build-quality.md#293-reproducible-builds-source_date_epoch-path-remapping-and-diffoscope)) |
| **Run queue** | List of tasks to execute, with their dependencies ([Section 7.4](../part-02-bitbake-internals/07-execution-engine.md#74-run-queue-construction-schedulers-and-bb_number_threads)) |

## S to T

| Term | Definition |
|---|---|
| **SBOM** | Software Bill of Materials: list of the components of a product ([Section 33.1](../part-08-security-compliance/33-sbom.md#331-why-an-sbom-and-what-regulators-and-customers-ask-for)) |
| **Setscene task** | Variant of a task that restores the result from shared state ([Section 9.3](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#93-shared-state-objects-setscene-tasks-and-relocation)) |
| **Shared state** | Cache of task results, also called sstate ([Section 9.3](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#93-shared-state-objects-setscene-tasks-and-relocation)) |
| **Signature** | Hash that identifies the inputs of a task ([Section 9.1](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#91-base-hash-task-hash-and-unified-hash)) |
| **Slot** | Partition, or group of partitions, that an update replaces ([Section 37.3](../part-08-security-compliance/37-ota-updates.md#373-integration-bundles-signatures-bootloader-handshake-and-rollback)) |
| **SPDX** | Standard for SBOM documents and license identifiers ([Section 33.2](../part-08-security-compliance/33-sbom.md#332-create-spdx-and-the-spdx-30-model)) |
| **SPL** | Secondary Program Loader: small first stage of U-Boot ([Section 23.1](../part-05-bsp-boot/23-boot-chain.md#231-rom-code-spl-tf-a-op-tee-and-u-boot-on-arm-uefi-on-x86)) |
| **SquashFS** | Compressed, read-only filesystem ([Section 20.5](../part-04-layers-distro-machine-image/20-images-rootfs.md#205-image_fstypes-ext4-squashfs-erofs-ubi-and-archives)) |
| **Stamp** | File that records that a task finished with a given signature ([Section 4.4](../part-01-foundations/04-build-directory.md#44-tmpdeploy-tmppkgdata-tmpstamps-and-tmplog)) |
| **Sysroot** | Directory with the headers and libraries that a recipe needs ([Section 14.2](../part-03-recipes-packaging/14-sysroots-toolchains.md#142-recipe-specific-sysroots-and-sysroot_dirs)) |
| **Target** | Device that runs the image. Also the name given to `bitbake` |
| **Task** | Step of a recipe, such as `do_compile` ([Section 11.6](../part-03-recipes-packaging/11-task-pipeline.md#116-adding-a-custom-task-without-breaking-caching-cleandirs-dirs-vardeps-and-nostamp)) |
| **Task hash** | Base hash combined with the hashes of the dependencies ([Section 9.1](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#91-base-hash-task-hash-and-unified-hash)) |
| **TF-A** | Trusted Firmware-A: secure boot firmware for Arm processors ([Section 23.1](../part-05-bsp-boot/23-boot-chain.md#231-rom-code-spl-tf-a-op-tee-and-u-boot-on-arm-uefi-on-x86)) |
| **TPM** | Trusted Platform Module: chip that stores keys and measures the boot ([Section 36.4](../part-08-security-compliance/36-verified-boot.md#364-storage-encryption-with-tpm-or-op-tee-key-sealing)) |
| **Triplet** | Name of a platform for a toolchain, such as `aarch64-oe-linux` ([Section 14.1](../part-03-recipes-packaging/14-sysroots-toolchains.md#141-build-host-and-target-triplets-in-openembedded)) |
| **Tune** | Compiler settings for a processor ([Section 14.6](../part-03-recipes-packaging/14-sysroots-toolchains.md#146-tune_features-defaulttune-and-package-architectures)) |

## U to Z

| Term | Definition |
|---|---|
| **UKI** | Unified Kernel Image: kernel, initramfs, and command line in one EFI file ([Section 36.2](../part-08-security-compliance/36-verified-boot.md#362-signed-u-boot-and-fit-images-uefi-secure-boot)) |
| **Unified hash** | Hash that replaces the task hash when hash equivalence finds the same output ([Section 9.4](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#94-hash-equivalence-bb_hashserve-output-hashes-and-early-cutoff)) |
| **uninative** | C library shipped with the build, so that native programs run on many hosts ([Section 9.5](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#95-uninative-and-sharing-native-artifacts-across-host-distributions)) |
| **Upstream** | Original project of a component ([Section 39.6](../part-09-production-maintenance/39-maintenance-migration.md#396-contributing-upstream-mailing-lists-b4-and-review)) |
| **VEX** | Statement that says whether a product is affected by a vulnerability ([Section 34.1](../part-08-security-compliance/34-vulnerability-management.md#341-cve-cvss-cpe-and-vex)) |
| **WIC** | Tool that assembles partitioned disk images ([Section 21.3](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#213-fileswic-for-kickstart-files-scriptslibwicpluginssource-for-plugins-and-the-split-of-wic-from-oe-core)) |
| **Worker** | Process that starts the tasks ([Section 7.1](../part-02-bitbake-internals/07-execution-engine.md#71-client-server-cooker-and-worker-processes)) |
| **Work directory** | Directory of one recipe with sources, build, packages, and logs ([Section 4.3](../part-01-foundations/04-build-directory.md#43-tmpwork-workdir-unpackdir-s-b-d-pkgd-and-temp)) |
| **WORKDIR, UNPACKDIR** | Variables for the work directory, and for the sources inside it ([Section 10.3](../part-03-recipes-packaging/10-recipe-anatomy.md#103-s-b-and-unpackdir-after-the-workdir-change)) |
