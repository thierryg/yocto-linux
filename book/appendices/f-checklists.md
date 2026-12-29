# Appendix F. Review checklists

These lists are for a code review or a release meeting. Copy the one that you need into your merge request template or your release ticket, and delete the lines that do not apply. An item that nobody can check needs a named owner and a reason.

Automate a check as soon as it is stable. The tables at the end of each section name the tool.

## Recipe

**Metadata**

- The file name gives the right `PN` and `PV`.
- `SUMMARY`, `HOMEPAGE`, `LICENSE`, and `LIC_FILES_CHKSUM` are set, and somebody read the license text ([Section 32.1](../part-08-security-compliance/32-license-compliance.md#321-license-syntax-lic_files_chksum-and-spdx-expressions)).
- `LICENSE` covers all the code that goes into the packages, not only the main file.
- `CVE_PRODUCT` matches the name in the CVE data, if it differs from the recipe name ([Section 34.3](../part-08-security-compliance/34-vulnerability-management.md#343-cve_product-cve_status-and-the-vex-class)).

**Sources**

- The revision is fixed: a full commit hash or a checksum. No `AUTOREV`.
- Git sources have `branch=` and, for a release, `tag=` ([Section 8.3](../part-02-bitbake-internals/08-fetchers.md#83-git-details-srcrev-autorev-tag-shallow-clones-lfs-and-submodules)).
- The URL contains no password or token ([Section 8.4](../part-02-bitbake-internals/08-fetchers.md#84-private-sources-ssh-tokens-and-netrc-without-leaking-credentials)).
- Each patch has `Upstream-Status` and `Signed-off-by`, and a `CVE:` line when it fixes one ([Section 15.4](../part-03-recipes-packaging/15-patches-devtool.md#154-patch-hygiene-upstream-status-sign-off-and-cve-tags)).
- `S` is not set when the default is correct, and never uses `WORKDIR` ([Section 10.3](../part-03-recipes-packaging/10-recipe-anatomy.md#103-s-b-and-unpackdir-after-the-workdir-change)).

**Build**

- Every library and tool is in `DEPENDS`, or comes from a class.
- Optional features use `PACKAGECONFIG`, with both the enable and the disable option ([Section 10.6](../part-03-recipes-packaging/10-recipe-anatomy.md#106-packageconfig-designing-optional-features)).
- No task downloads anything after `do_fetch` ([Section 7.5](../part-02-bitbake-internals/07-execution-engine.md#75-task-environment-filtered-variables-network-isolation-fakeroot-and-pseudo)).
- The build uses the compiler and the flags that BitBake provides.
- The recipe builds with an empty `tmp/` and without shared state.

**Packages**

- The packages contain only what the target needs. Development files are in `-dev`.
- Scripts and plugins that are loaded at run time have an explicit `RDEPENDS` ([Section 13.3](../part-03-recipes-packaging/13-packaging.md#133-rdepends-rrecommends-rconflicts-rprovides-and-rreplaces)).
- Services use `systemd.bbclass`, and run as a user other than root when possible ([Section 35.4](../part-08-security-compliance/35-system-hardening.md#354-service-sandboxing-with-systemd)).
- Package scripts work on the build host, or are not needed at all ([Section 13.4](../part-03-recipes-packaging/13-packaging.md#134-package-scripts-first-boot-execution-and-read-only-root-filesystems)).
- Each `INSANE_SKIP` has a comment with the reason ([Section 29.1](../part-07-quality-ci/29-build-quality.md#291-insanebbclass-error_qa-warn_qa-and-insane_skip-discipline)).
- A test exists: a `ptest` or a runtime test case ([Section 30.1](../part-07-quality-ci/30-automated-testing.md#301-ptest-writing-packaging-and-running)).

| Check | Tool |
|---|---|
| QA of recipe and packages | `bitbake <recipe>`, with `ERROR_QA` complete |
| Content of the packages | `oe-pkgdata-util list-pkg-files -p <recipe>` |
| Reproducibility | Two builds in different directories, then `diffoscope` |

## Layer

- The layer has one role: BSP, distro, or application ([Section 17.2](../part-04-layers-distro-machine-image/17-layer-design.md#172-separation-of-bsp-distro-and-application-layers)).
- Adding the layer changes nothing until the user selects its machine or its distro. `yocto-check-layer` tests this with signatures ([Section 17.4](../part-04-layers-distro-machine-image/17-layer-design.md#174-validation-with-yocto-check-layer)).
- `LAYERSERIES_COMPAT` names only releases that you build and test.
- `LAYERDEPENDS` is complete. Optional layers use `BBFILES_DYNAMIC` ([Section 17.3](../part-04-layers-distro-machine-image/17-layer-design.md#173-bbmask-bbfiles_dynamic-and-dynamic-layers)).
- `BBFILE_PRIORITY` is not used to hide a recipe without a comment.
- There is a `README` with the maintainer and the patch process, a license file, and a `SECURITY` file.
- Each `.bbappend` still applies, and each one has a reason to exist. Small ones use `%` ([Section 15.6](../part-03-recipes-packaging/15-patches-devtool.md#156-bbappend-best-practices-and-when-a-fork-is-better)).
- No copy of an upstream recipe without a note on its origin and version.
- No key, password, or customer data is in the Git history.
- Kickstart files are in `files/wic/` ([Section 21.3](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#213-fileswic-for-kickstart-files-scriptslibwicpluginssource-for-plugins-and-the-split-of-wic-from-oe-core)).
- The CI parses the layer for each machine, and builds it at least once a week.

| Check | Tool |
|---|---|
| Structure and signatures | `yocto-check-layer` |
| Hidden recipes | `bitbake-layers show-overlayed` |
| Append files | `bitbake-layers show-appends` |

## BSP

**Vendor BSP, before you select it** ([Section 19.5](../part-04-layers-distro-machine-image/19-machine-configuration.md#195-assessing-the-quality-of-a-vendor-bsp))

- A branch exists for your release, and its last commit is recent.
- The kernel is based on an LTS version, and somebody publishes security updates for it ([Section 24.7](../part-05-bsp-boot/24-linux-kernel.md#247-choosing-a-kernel-version-vendor-stable-or-lts-and-the-maintenance-cost-of-each)).
- The list of patches on the kernel and on U-Boot is known, with their upstream status.
- The boot chain can be verified with your own keys ([Section 36.1](../part-08-security-compliance/36-verified-boot.md#361-chain-of-trust-from-rom-fuses-to-the-root-filesystem)).
- The licenses of the binary firmware allow you to redistribute it.

**Your machine**

- The machine file contains hardware facts only. No image content, no init system.
- Only the packages needed to boot are in `MACHINE_ESSENTIAL_EXTRA_RDEPENDS` ([Section 19.3](../part-04-layers-distro-machine-image/19-machine-configuration.md#193-machine_essential_extra_rdepends-and-related-variables)).
- Recipes that depend on the board set `COMPATIBLE_MACHINE`, and use `PACKAGE_ARCH = "${MACHINE_ARCH}"`.
- Kernel options are in fragments, and `do_kernel_configcheck` reports nothing ([Section 24.3](../part-05-bsp-boot/24-linux-kernel.md#243-configuration-fragments-scc-files-and-do_kernel_configcheck)).
- `/sys/kernel/debug/devices_deferred` is empty after boot ([Section 25.3](../part-05-bsp-boot/25-device-tree-bring-up.md#253-bring-up-checklist-from-uart-to-network-boot)).
- The watchdog is active from the bootloader to the application ([Section 26.2](../part-05-bsp-boot/26-init-system-integration.md#262-services-sockets-watchdogs-and-presets-in-recipes)).
- The storage layout has room for the next kernel and for a second slot ([Section 21.4](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#214-ab-partitioning-data-partitions-and-alignment-for-emmc)).

**Tests on the board**

- Memory stress test over the temperature range.
- One hundred cold boots without an error.
- Power cut during a write, and during an update.
- Every connector tested, with the result stored for the serial number.
- Recovery of a board with an empty or damaged storage, following the written procedure.

## Production release

**Sources and build** ([Chapter 31](../part-07-quality-ci/31-continuous-integration.md))

- Each layer is at a fixed revision, and no layer has local changes.
- The version number is a release number, and the tag exists.
- The build ran in CI, not on a developer's computer.
- Downloads are archived, and a build with `BB_NO_NETWORK = "1"` works.
- The base is the last point release, or the difference is explained ([Section 34.5](../part-08-security-compliance/34-vulnerability-management.md#345-point-release-tracking-compared-with-cherry-picks)).

**Image content** ([Section 35.2](../part-08-security-compliance/35-system-hardening.md#352-removing-development-features-from-production-images))

- `IMAGE_FEATURES` contains none of `allow-empty-password`, `allow-root-login`, `empty-root-password`, or `tools-debug`.
- No default password, no shared SSH host key, no private key.
- Only the expected ports listen on the network.
- The serial console is disabled or protected in U-Boot and in Linux ([Section 35.3](../part-08-security-compliance/35-system-hardening.md#353-credentials-ssh-host-keys-and-serial-console-access)).
- The build history was compared with the previous release, and each new package is explained ([Section 29.2](../part-07-quality-ci/29-build-quality.md#292-buildhistory-and-output-comparison-between-builds)).

**Security**

- Boot firmware, kernel, and root filesystem are verified, and a modified image does not boot ([Chapter 36](../part-08-security-compliance/36-verified-boot.md)).
- The image is signed with the production key, and the development key is refused.
- The CVE report was reviewed, and each open entry has a decision with a reason ([Section 34.4](../part-08-security-compliance/34-vulnerability-management.md#344-triage-process-backports-and-kernel-cve-volume)).

**Compliance**

- The SBOM is valid and stored with the release ([Section 33.5](../part-08-security-compliance/33-sbom.md#335-validation-storage-and-delivery-with-each-release)).
- License manifest and texts are available to the customer ([Section 32.3](../part-08-security-compliance/32-license-compliance.md#323-license-manifests-and-deploying-license-texts)).
- The source archive is complete, and one package was rebuilt from it ([Section 32.4](../part-08-security-compliance/32-license-compliance.md#324-source-delivery-with-archiver)).
- The EU documents are ready if the product is sold there ([Section 34.6](../part-08-security-compliance/34-vulnerability-management.md#346-eu-cyber-resilience-act-effect-on-a-yocto-based-product)).

**Update** ([Chapter 37](../part-08-security-compliance/37-ota-updates.md))

- The update was installed from each version that is in the field.
- A rollback was demonstrated, for a bad kernel and for a bad application.
- A bundle for another product is refused.
- Data written by the new version does not break the old one after a rollback, or the limit is documented.
- The rollout starts with a small group of devices, with a criterion to stop.

**Tests and archive**

- Runtime tests passed on the final image, or on an image that differs only by the test login ([Section 30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware)).
- The archive contains images, update bundle, SBOM, reports, debug packages, SDK, and layer revisions.
- The owner of security updates is named, and so is the end date of the support ([Section 39.1](../part-09-production-maintenance/39-maintenance-migration.md#391-update-policy-point-releases-lts-changes-and-support-windows)).

| Check | Tool |
|---|---|
| Difference with the last release | `buildhistory-diff`, `resulttool regression` |
| Content rules | A function in `IMAGE_QA_COMMANDS` that stops the build |
| Fixed revisions | `bitbake-setup status`, `kas lock`, or the layer script |
