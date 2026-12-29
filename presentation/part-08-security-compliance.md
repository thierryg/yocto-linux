# Part VIII: Security and compliance

Licenses, SBOM, vulnerabilities, verified boot, and updates in the field

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 32 | License compliance | |
| 33 | SBOM | Lab 15 |
| 34 | Vulnerability management | Lab 15 |
| 35 | System hardening | |
| 36 | Verified boot and data protection | Lab 16 |
| 37 | OTA updates | Lab 17 |

> **Trainer:** Start the kernel build of Labs 16 and 17 before the first slide. Ask the group who already received a customer question about a CVE, and how long the answer took.

## 32. `LICENSE` is metadata, so the build can check it

| Item | Role |
|---|---|
| `LICENSE` | SPDX identifiers with "and" (`&`) or "or" (vertical bar) |
| `LICENSE:${PN}-lib` | License of one package |
| `LIC_FILES_CHKSUM` | Detects a change of the text |
| `NO_GENERIC_LICENSE` | Text for a custom license |
| `CLOSED` | Internal code, no text |

6.1 changes the syntax to SPDX expressions with `AND` and `OR`.

## `INCOMPATIBLE_LICENSE`: refuse at build time

```bitbake
# Distro policy
INCOMPATIBLE_LICENSE = "GPL-3.0* LGPL-3.0* AGPL-3.0*"

# One package, one license, one reason
INCOMPATIBLE_LICENSE_EXCEPTIONS = "gdbserver:GPL-3.0-only"
```

- Only target packages are checked, not the cross-compiler.
- `MIT | GPL-3.0-only` passes: there is an acceptable choice.
- The image fails if a refused package gets in.

## `LICENSE_FLAGS`: ask for an agreement

```bitbake
LICENSE_FLAGS = "commercial"                 # in the recipe
LICENSE_FLAGS_ACCEPTED = "commercial_ffmpeg" # in the distro
```

- Often about patents or contracts, not copyright
- Accept with the recipe name. `commercial` alone accepts everything, including future recipes.

## Decision for a new component

1. License known, `LICENSE` correct? If not, fix the recipe.
2. `LICENSE_FLAGS` set? Check the contract, and accept for this recipe.
3. In `INCOMPATIBLE_LICENSE`? Replace it, or ask for a legal review and one exception.
4. Copyleft? Source archive, texts, and written offer.
5. Permissive? License text and notices.

The complete flowchart is Figure D32.1 in the book.

## What to deliver

| Artifact | Source |
|---|---|
| Packages of the root file system | `license.manifest` |
| Bootloader and kernel | `image_license.manifest` |
| License texts | `COPY_LIC_DIRS`, `lic-pkgs`, or a web page |
| Source code and patches | `archiver` class |
| Build instructions | Your layers and configuration |

> **Trainer:** The second and last lines are the ones that teams forget. Ask who publishes the layers with the source archive.

## `archiver`: sources with each release

```bitbake
INHERIT += "archiver"
ARCHIVER_MODE[src] = "original"
ARCHIVER_MODE[recipe] = "1"
COPYLEFT_LICENSE_INCLUDE = "GPL* LGPL* AGPL* MPL*"
COPYLEFT_RECIPE_TYPES = "target"
```

- The filter follows `LICENSE`: a wrong value means a missing source.
- Test the archive: rebuild on a machine without your network.

## GPLv3 and locked devices

- GPLv3 asks for "installation information" for consumer products.
- A device that only accepts signed images conflicts with it.
- Options: no GPLv3 code, a documented unlock, or legal advice.
- Usual carriers: `bash`, `coreutils`, `readline`, `gdbserver`

> **Trainer:** This is engineering practice, not legal advice. Decide before the hardware design is frozen.

## 33. Why a build-time SBOM

| Method | Sees | Misses |
|---|---|---|
| Image scan | Files, package database | Patches, options, static code |
| Build system | Recipes, patches, options | Undeclared bundled code |

- Finds affected releases in minutes
- Required by the CRA in the technical documentation

## SPDX 3.0 is a graph

| Element | Describes |
|---|---|
| `software_Package` | Recipe, binary package, download, root file system |
| `software_File` | Source, patch, or installed file |
| `build_Build` | One task, with inputs and outputs |
| `Relationship` | A typed link: `generates`, `hasOutput`, `dependsOn` |
| `security_Vulnerability` | One CVE |
| VEX relationships | Fixed, affected, or not affected |

`software_primaryPurpose` separates a recipe from a package.

## One package in the graph

{{diagram D33.2}}

## Add evidence to the SBOM

```bitbake
SPDX_INCLUDE_KERNEL_CONFIG = "1"
SPDX_INCLUDE_PACKAGECONFIG = "1"
SPDX_PACKAGE_SUPPLIER_name = "Acme Devices"
SPDX_PACKAGE_SUPPLIER_type = "organization"
SPDX_PACKAGE_URLS:append = " pkg:github/davegamble/cjson@v${PV}"
```

- Options prove that vulnerable code is absent.
- The default purl is `pkg:yocto/<layer>/<recipe>@<version>`.

## From recipe to image

| Task | Document |
|---|---|
| `do_create_recipe_spdx` | Identity, CPE, VEX |
| `do_create_spdx` | Build, sources, packages |
| `do_create_package_spdx` | Runtime dependencies |
| `do_create_rootfs_spdx` | Installed packages |
| `do_create_image_sbom_spdx` | One complete file |

Result: `<image>-<machine>.rootfs.spdx.json`

## Deliver and keep the SBOM

- Validate syntax, completeness, and truth.
- Store it with the image that it describes, and sign it.
- Keep it for the whole support period.
- Decide who gets it: it contains internal names.
- Never edit it by hand. Fix the recipe.

## 34. CVE, CVSS, CPE, VEX

| Term | Trap |
|---|---|
| CVE: identifier | Records can be wrong |
| CVSS: severity | Not the risk in your product |
| CPE: product name | May differ from the recipe name |
| VEX: statement | Needs evidence |

## `sbom-cve-check` replaces `cve-check`

```bash
bitbake-config-build enable-fragment \
    core/yocto/sbom-cve-check
bitbake training-image
```

- Reads the SBOM, the NVD feeds, and the CVE list
- Reports next to the image, in JSON and SPDX
- Kernel: ignores CVEs in files that are not compiled
- Set `BB_GIT_SHALLOW = "1"`: the databases are large.

## Say it in the metadata

```bitbake
CVE_PRODUCT = "davegamble:cjson cjson_project:cjson"

CVE_STATUS[CVE-2025-57052] = \
    "not-applicable-config: cJSON_Utils.c is not built"
CVE_STATUS[CVE-2026-67216] = \
    "vulnerable-investigating: no upstream fix yet"
```

- Patches: `CVE:` line, or the ID in the file name
- `not-applicable-*` hides the CVE. `vulnerable-*` does not.

> **Trainer:** An empty report is suspicious. Lab 15 starts with a library that seems to have no CVE at all.

## Life cycle of a CVE in a product

| State | Leaves it when |
|---|---|
| New | Somebody confirms or rejects the match |
| Not affected | An option or version changes: back to New |
| Affected | A fix exists, or a mitigation is in place |
| Fixed | It is in a signed release |
| Released | The devices installed it |

"Fixed in Git" protects nobody. Measure the last line.

## Triage: cheap questions first

1. Is the match right?
2. Is the code in the product?
3. Can an attacker reach it?
4. Is it exploited now?
5. What is the cheapest safe fix?

Kernel: follow the stable branch, filter on compiled files, and remove drivers. No review one by one.

## Point release or cherry-pick

| Strategy | Cost |
|---|---|
| Each point release | A test campaign |
| Stable branch | An intermediate state |
| Freeze and cherry-pick | Grows every month |

Cherry-pick only for an urgent fix, and drop it at the next update.

## From CVE to fielded fix

{{diagram D34.1}}

## EU Cyber Resilience Act: dates

| Date | What applies |
|---|---|
| 11 June 2026 | Conformity assessment bodies |
| 11 September 2026 | Reporting, Article 14 |
| 11 December 2027 | All requirements |

- Exploited vulnerability: early warning in 24 h, notification in 72 h
- Support period: five years at least, in most cases
- Reporting also covers products already on the market.

> **Trainer:** Checked in December 2026 in Regulation (EU) 2024/2847. Not legal advice: look for later amendments and guidance before each session.

## Lab 15. SBOM and CVE triage

- A vendored library has no CVE in the report. Why?
- Correct the product name, and sort the CVEs that appear.
- Backport two fixes, and justify the others.
- `verify.sh` checks that each open CVE has a reason.

[Lab 15](../labs/lab-15-sbom-cve/README.md)

## 35. Compiler flags are on by default in 6.0

| Flag | Effect |
|---|---|
| `-fstack-protector-strong` | Stack overflow detection |
| `-D_FORTIFY_SOURCE=2` | Buffer checks |
| PIE | Address randomization |
| `-z relro -z now` | Read-only relocations |

Check the binary with `readelf`, not the variable.

## Attack surface

{{diagram D35.1}}

## Production is a different image

- Two recipes: production, and development on top of it
- Guard: skip the image if a development feature is active
- `EXTRA_IMAGE_FEATURES` in `local.conf` also changes production.
- `debug-tweaks` no longer exists. Each option has its own name.
- Compare the package list with an approved one.

## Credentials and consoles

- No common password. Unique for each device, or keys only.
- SSH host keys: on the data partition, never in the image
- No login prompt on the serial console
- `CONFIG_BOOTDELAY=-2`: no U-Boot prompt

> **Trainer:** Ask what happens to the host keys with a read-only root. OE-Core puts them in RAM, so they change at each boot.

## Sandbox a service

```ini
[Service]
DynamicUser=yes
StateDirectory=acme-sensord
ProtectSystem=strict
DevicePolicy=closed
DeviceAllow=/dev/i2c-1 rw
NoNewPrivileges=yes
CapabilityBoundingSet=
SystemCallFilter=@system-service
```

Measure: `systemd-analyze security acme-sensord.service`

## SELinux or AppArmor

| | SELinux | AppArmor |
|---|---|---|
| Rules | Labels | Paths |
| Layer | `meta-selinux` | `meta-security` |
| Effort | Complete policy | One profile per service |

First systemd, then AppArmor for exposed services, then SELinux if it is required.

## Kernel options and modules

- Fragment in your layer: `RANDOMIZE_BASE`, `HARDENED_USERCOPY`, `INIT_ON_ALLOC_DEFAULT_ON`
- Remove `DEVMEM`, `KEXEC`, and unused drivers.
- `MODULE_SIG_FORCE` with **your** key, not a random one
- `kernel-modsign` in `meta-integrity`
- Without modules: simpler and stronger

## 36. Chain of trust

![Chain of trust](../illustrations/i36.1-chain-of-trust.svg)

## Verified boot, step by step

{{diagram D36.1}}

## Device life cycle

| State | Meaning |
|---|---|
| Blank | Chip delivered, nothing in the fuses |
| Development | Development keys, never shipped |
| Provisioned | Hash of the production key in the fuses |
| Locked | Checks enforced, JTAG closed. No way back |
| Fielded | Signed updates only |
| Return, retired | Secrets renewed or erased |

## Sign the FIT configuration

```bitbake
UBOOT_SIGN_ENABLE = "1"
UBOOT_SIGN_KEYDIR = "${ACME_KEYDIR}"
UBOOT_SIGN_KEYNAME = "acme-dev"
KERNEL_CLASSES += "kernel-fit-extra-artifacts"
INITRAMFS_IMAGE = "acme-initramfs"
```

- Recipe `linux-yocto-fitimage`, class `kernel-fit-image`
- Lock the environment, the console, and the old image format too.
- UEFI: `uki` class with `UKI_SB_KEY`

## `dm-verity`: check each block when it is read

- Hash tree, with one root hash of 32 bytes
- `dm-verity-img` class from `meta-security`
- Root hash in the initramfs, inside the signed FIT image
- Read-only root file system, state on another partition
- New root file system = new FIT image

> **Trainer:** Ask where the root hash is stored. If it is in an unsigned file, dm-verity only finds flash errors.

## Encryption: where is the key?

| Location | Protection |
|---|---|
| File on the same disk | None |
| TPM, bound to PCRs | Stolen disk, other software |
| OP-TEE or SoC engine | Stolen disk |

- Useless without verified boot
- A changed PCR after an update locks your data.

## Keys

| | Development | Production |
|---|---|---|
| Created by | Script | Ceremony |
| Stored in | Local directory | HSM, with a backup |
| Accepted by | Lab boards | Shipped devices |

- One key per role, several hashes in the fuses
- Rotation: ship a release that trusts both keys.

## Lab 16. Signed FIT image and `dm-verity`

- Build the chain for QEMU, with keys from a script.
- Change one byte in the kernel: U-Boot refuses it.
- Change one byte in the root file system: I/O error
- Sign with another key: U-Boot refuses it.

[Lab 16](../labs/lab-16-signed-fit-verity/README.md)

> **Trainer:** The kernel is built from source. QEMU has no fuses and supplies its own device tree, so the lab adds the public key to that one.

## 37. Update models

| Model | Atomic | Remark |
|---|---|---|
| A/B images | Yes | Twice the space |
| Recovery | No | Device stops |
| Delta | With A/B | Less traffic |
| File tree | Yes | OSTree |
| Containers | Per application | Base still needs a method |
| Packages | No | Development only |

## Choose a tool

| | Strength |
|---|---|
| RAUC | Small, strict, declarative, D-Bus API |
| SWUpdate | Handlers for unusual hardware |
| Mender | Complete service with a server |
| OSTree | File trees, many versions |

Ask: do you need a server, and who maintains the integration?

## A/B update with rollback

{{diagram D37.1}}

## Slot status

{{diagram D37.2}}

## Three things make the rollback work

- Hardware watchdog, for a kernel that hangs
- `panic=5`, for a kernel that panics
- Health check before `boot-complete.target`, for a system that starts but does not work

The best check: can this version install the next update?

> **Trainer:** Do not test an external server in the health check. When the server is down, the whole fleet would roll back.

## Bootloader updates

- Usually not necessary
- Safe only with a hardware switch between two copies
- eMMC boot partitions: RAUC slot type `boot-emmc`
- One location only: no update in the field
- The new bootloader must start the old system.

## Data and rollout

- Version the data format. Migrate in one transaction.
- After a rollback, the old application reads the new data.
- Internal devices, 1%, 10%, all
- Random polling delay, automatic stop on rollbacks
- Test from the oldest version in the field.

## Lab 17. A/B update with rollback

- Write the slot configuration and the boot script.
- Install version 2.0 in slot B.
- Try a bundle from a foreign signer.
- Install a broken version, and do not touch the console.

[Lab 17](../labs/lab-17-ab-update/README.md)

## Recap

- License policy, SBOM, and CVE report belong to the build, not to a document written later.
- An empty CVE report needs an explanation.
- A chain of trust ends at its first gap.
- A rollback works only if a failed boot costs an attempt.
- Keys and their rotation come before the first device.

> **Trainer:** Return to the customer question of the first slide. Each participant names the artifact that would answer it.
