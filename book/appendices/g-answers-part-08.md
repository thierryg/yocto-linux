# Appendix G.8. Answers to the review questions of Part VIII

Answers to the questions of [Part VIII](../part-08-security-compliance/00-introduction.md).

## Chapter 32

1. Yes. With `|`, the recipient chooses, and MIT is not on the list of refused licenses. The check looks for an acceptable alternative.
2. The check covers packages for the target. Native, cross, and SDK tools do not ship in the product, so they are skipped.
3. `INCOMPATIBLE_LICENSE` refuses licenses because of their terms, and the distro decides. `LICENSE_FLAGS` is set by a recipe that needs an explicit agreement, often about patents or a contract, and the user accepts it with `LICENSE_FLAGS_ACCEPTED`.
4. The components outside the root file system, such as the bootloader and the kernel, are in `image_license.manifest`. The layers with the recipes and the configuration are also missing: the source archive alone does not contain everything that controls the build. The license texts are a third possible answer.
5. For a consumer product, GPLv3 requires that the user can install and run a modified version. A device that only accepts software signed by the manufacturer prevents this.

## Chapter 33

1. The scan sees only a name and a version. The build knows that a patch fixes the CVE, because the patch has a `CVE:` tag, and writes this into the SBOM as a VEX statement.
2. Both are `software_Package` elements. The property `software_primaryPurpose` is `specification` for the recipe and `install` for the binary package.
3. `SPDX_INCLUDE_KERNEL_CONFIG` records the kernel options, and `SPDX_INCLUDE_PACKAGECONFIG` records the features of each recipe.
4. The SBOM shows only the application. Package the parser in its own recipe and link to it. If this is not possible, declare the copy with an additional package URL and an additional `CVE_PRODUCT` value.
5. Devices in the field still run this release. When a new CVE appears, you search the archived SBOM instead of rebuilding an old source tree.

## Chapter 34

1. The product name. The default `CVE_PRODUCT` is the recipe name, and the databases may use another vendor or product. An empty result can be a false negative.
2. It is correct when the vulnerable code is not compiled or not enabled in this build. Tie the value to the option that controls it, with `bb.utils.contains()`, so that the status changes when the configuration does.
3. The product is vulnerable, and only the decision is pending. `Ignored` would remove the CVE from the warnings, and nobody would look at it again.
4. The list of compiled source files in the SBOM (`SPDX_INCLUDE_COMPILED_SOURCES`), and the affected files in the CVE record. If they have nothing in common, the vulnerable code is not in the kernel.
5. Run the scanner on the archived SBOM of the release with the current databases. No build is necessary.
6. The early warning about an actively exploited vulnerability or a severe incident goes to the CSIRT and ENISA. The archived SBOMs show which releases contain the component.

## Chapter 35

1. The makefile of the daemon replaces `CFLAGS`, or the binary is prebuilt. Inspect the binary itself with `readelf`, and look at the compile log. The value of the variable proves nothing.
2. The guard runs in each build and stops it. A rule in the wiki depends on a person who remembers it, and a `local.conf` can add a development feature without any visible change in the recipe.
3. A key in the image is the same on all devices, so anybody with one device or the image can impersonate the others. A key in RAM changes at each boot, so users get used to accepting unknown keys.
4. For example `DynamicUser=yes`, `DevicePolicy=closed` with `DeviceAllow=/dev/i2c-1 rw`, `RestrictAddressFamilies=AF_INET AF_INET6`, `ProtectSystem=strict`, and `CapabilityBoundingSet=`.
5. `dm-verity` protects the module files on the storage. Signatures also stop an attacker with `root` rights who loads a module from another place, such as a RAM file system.

## Chapter 36

1. Interrupt the boot, then load another kernel or change `bootargs`, for example with `init=/bin/sh`. The signatures are valid but never checked on this path.
2. A signature for each image proves that each one is authentic, but not that they belong together. An attacker could combine an old kernel with another device tree or initramfs.
3. It still detects flash errors and accidental changes. It does not stop an attacker, who can replace the file system and the root hash together.
4. The TPM releases the key only when the PCRs contain the recorded values. The new kernel gives another measurement, so the TPM refuses. Use stable PCRs or a signed policy, or seal the key again before the reboot.
5. It accepts the old release, because the signature is still valid. Rollback protection needs a version counter in protected hardware.
6. Ship an intermediate release that is signed with the old key and trusts both keys. Wait until all devices have it, sign the next releases with the new key, and then ship a release that no longer trusts the old one.

## Chapter 37

1. A hang or a power cut during the boot must cost one attempt. If U-Boot saved the counter afterward, a kernel that never returns would be tried without end.
2. The health check. It fails, so `mark-good` does not run, and the device reboots until the counter is 0. U-Boot then starts the previous slot.
3. Package updates are not atomic, so a power cut can leave a mixed state. They also create combinations of versions that nobody tested.
4. Do not update it in the field. If it cannot be avoided, treat it as a repair with physical access. For the next hardware, choose storage with two boot partitions.
5. The old application may not read the new format. Keep the format compatible with the previous version, or save a copy before the migration and restore it after a rollback.
6. It refuses the installation of a bundle older than the limit, even with a valid signature. It does not stop someone who writes to the storage directly, because it is only a check in the update tool.
