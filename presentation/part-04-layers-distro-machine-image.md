# Part IV: Layers, distro, machine, and image

From recipes to a product: ownership, policy, hardware, and storage

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 17 | Layer design | Lab 8 |
| 18 | Distro configuration | Lab 8 |
| 19 | Machine configuration | Lab 11 |
| 20 | Images and root filesystems | Lab 9 |
| 21 | Storage layout with WIC | Lab 9 |
| 22 | Configuration at scale | Self-study |

> **Trainer:** One question comes back in every chapter: where does this setting belong? Ask the group for examples from their own `local.conf` and sort them at the end of the part.

## 17. What `layer.conf` declares

| Variable | Effect |
|---|---|
| `BBFILE_COLLECTIONS` | Name of the layer |
| `BBFILE_PATTERN` | Files that belong to it |
| `BBFILE_PRIORITY` | Order of recipes and append files |
| `LAYERDEPENDS` | Collections it needs |
| `LAYERSERIES_COMPAT` | Releases it was tested with |

The collection name is not the directory name: `meta-oe` is `openembedded-layer`.

## 17. Three kinds of layers

| Layer | Contains | Must not contain |
|---|---|---|
| BSP | Machines, kernel, bootloader, firmware | A distro, applications |
| Distro | Policy, package groups, images | A machine |
| Application | Your own software | Global configuration |

A layer has **no effect** until the user selects its machine or its distro.

> **Trainer:** The distro layer does not depend on the BSP layer. The build directory brings them together. That is what makes a second board cheap.

## 17. Conditional append files

```bitbake
# Distro layer: only when DISTRO = "acme"
do_install:append:acme() {
    echo "Property of ACME." >> ${D}${sysconfdir}/issue
}

# BSP layer: only for this machine
SRC_URI:append:acme-gateway = " file://0001-fix.patch"

# Only when the other layer is present
BBFILES_DYNAMIC += "\
    networking-layer:${LAYERDIR}/dynamic-layers/networking-layer/recipes-*/*/*.bbappend"
```

## 17. Which recipe, which append file?

- Priority comes **before** version
- `PREFERRED_VERSION` searches all layers
- Append files apply from low to high priority: the last assignment wins
- Priority does not affect `conf/` files and classes: `BBPATH` order does
- An append file without a recipe is a fatal error
- Inspect with `bitbake-layers show-overlayed` and `show-appends`

> **Trainer:** Ask first: layer A has priority 10 and version 1.0, layer B has priority 5 and version 2.0. Which one wins? Most people answer 2.0.

## 17. `yocto-check-layer`

- Runs in a build directory **without** the layer
- Checks the README, the security policy, and patch status
- Parses everything, for each machine you name
- Compares all task signatures with and without the layer
- Needs no compilation: run it in CI on every change

`test_signatures` finds the append files that disturb other users.

## 17. Repositories and revisions

| Strategy | Main advantage |
|---|---|
| One repository per layer | Clear ownership |
| One repository for your layers | Atomic changes |
| Everything in one repository | One revision identifies the build |

- A branch is not a revision: a release records commits
- `bitbake-layers create-layers-setup` writes a script and a JSON file
- `bitbake-setup` also records the machine and the distro

## 18. Why not Poky?

- Poky is the test distro of the Yocto Project
- Its features and versions follow the test matrix, not your product
- It uses SysVinit; the OE-Core default in 6.0 is systemd
- The device identifies itself as Poky
- Without your own distro, policy collects in `local.conf`

## 18. A minimal distro

```bitbake
DISTRO = "acme"
DISTRO_NAME = "ACME Linux"
DISTRO_VERSION = "1.0.0"
SDK_VENDOR = "-acmesdk"

INIT_MANAGER = "systemd"
DISTRO_FEATURES_OPTED_OUT += "3g alsa bluetooth nfc \
    opengl pulseaudio vulkan wayland wifi x11"

PACKAGE_CLASSES ?= "package_ipk"
PREFERRED_VERSION_linux-yocto ?= "6.18%"
```

> **Trainer:** This is the distro of Lab 8. Point out the weak assignments: a developer can test another kernel without a change in the layer.

## 18. The effective feature set

- Your value of `DISTRO_FEATURES` is kept
- `DISTRO_FEATURES_DEFAULTS` is **added** to it
- `DISTRO_FEATURES_OPTED_OUT` filters the defaults
- The init manager adds its own features
- `DISTRO_FEATURES = "ipv4"` does not remove `x11`
- `*` in the opt-out list removes all defaults

In 5.0 the names were `..._BACKFILL` and `..._BACKFILL_CONSIDERED`.

> **Trainer:** This is a frequent migration problem from 5.0. A distro that assigned a short list suddenly has all the defaults. Compare the effective values before and after.

## 18. Init, C library, package format

| Variable | Default in 6.0 | Alternatives |
|---|---|---|
| `INIT_MANAGER` | `systemd` | `sysvinit`, `mdev-busybox` |
| `TCLIBC` | `glibc` | `musl`, `newlib`, `picolibc`, `baremetal` |
| `PACKAGE_CLASSES` | `package_ipk` | `package_rpm`, `package_deb` |

- Set `INIT_MANAGER` explicitly: the default changed in 6.0
- Keep one package format

## 18. Versions and providers

- `PREFERRED_VERSION`: a warning if it is missing
- `REQUIRED_VERSION`: an error if it is missing
- `PREFERRED_PROVIDER_virtual/kernel`: one implementation
- Pin the kernel series and certified components only
- A pin on a stable branch also blocks security fixes

## 19. A machine file states facts

```bitbake
require conf/machine/include/acme-soc.inc

KERNEL_DEVICETREE = "acme/acme-gateway-revb.dtb"
UBOOT_MACHINE = "acme_gateway_defconfig"
SERIAL_CONSOLES = "115200;ttyS0"
MACHINE_FEATURES = "ext2 usbhost vfat wifi"

MACHINE_ESSENTIAL_EXTRA_RDEPENDS += "kernel-module-acme-pmic"
MACHINE_EXTRA_RRECOMMENDS += "linux-firmware-ath10k"
WKS_FILE ?= "acme-gateway.wks.in"
```

No init system, no package format, no `IMAGE_INSTALL`.

## 19. Features and overrides

- `MACHINE_FEATURES`: what the board has
- `DISTRO_FEATURES`: what the product supports
- `COMBINED_FEATURES`: both, used by the base package groups
- `MACHINEOVERRIDES`: from general to specific; the last name wins
- Machine-specific recipes set `PACKAGE_ARCH = "${MACHINE_ARCH}"`

> **Trainer:** Example: the board has Wi-Fi, the distro opts out. The BSP stays truthful and the product has no Wi-Fi tools.

## 19. Packages the board needs

| Variable | Missing package | Reaches |
|---|---|---|
| `MACHINE_ESSENTIAL_EXTRA_RDEPENDS` | Error | Every bootable image |
| `MACHINE_ESSENTIAL_EXTRA_RRECOMMENDS` | Ignored | Every bootable image |
| `MACHINE_EXTRA_RDEPENDS` | Error | `packagegroup-base` |
| `MACHINE_EXTRA_RRECOMMENDS` | Ignored | `packagegroup-base` |

Use `RRECOMMENDS` for kernel modules: the driver may be built in.

## 19. SoC families

- One include file for the SoC, required by each board
- `SOC_FAMILY` adds an override for all boards with the chip
- A tune selects compiler flags and the package architecture
- A common tune shares packages and cache between boards
- Set `DEFAULTTUNE` before the `require` line of the tune file

## 19. Is this vendor BSP good?

| Question | Warning sign |
|---|---|
| Supports your release? | Compatibility edited by hand |
| Stays in its role? | You must use its distro |
| Changes to OE-Core? | Unconditional append files |
| Kernel? | Thousands of private commits |
| Security? | Nobody answers about a CVE |

Isolate a poor BSP: your distro, your machine file, `BBMASK`, a pinned revision.

> **Trainer:** Ask participants to rate the BSP they use today. The number of `BBMASK` entries and private kernel commits is a good first measure.

## 20. An image installs packages

```bitbake
SUMMARY = "ACME gateway production image"
LICENSE = "MIT"

IMAGE_INSTALL = "\
    packagegroup-core-boot \
    packagegroup-acme-base \
    ${CORE_IMAGE_EXTRA_INSTALL} \
"
IMAGE_LINGUAS = ""

inherit core-image
```

In `local.conf`, never `IMAGE_INSTALL +=`: it removes the defaults.

## 20. Development extends production

- The production image is the reference
- The development image requires it and adds tools and logins
- Both use the **same binaries**, so tests remain valid
- `debug-tweaks` no longer exists: list each feature
- Let the build fail if production contains a debug feature

> **Trainer:** The opposite direction, production as development minus tools, ships every forgotten debug feature.

## 20. From packages to files

- `do_rootfs`: package manager, post-install scripts, `ROOTFS_POSTPROCESS_COMMAND`
- `do_image_qa`: tests on the directory
- `do_image`: `IMAGE_PREPROCESS_COMMAND`
- `do_image_<type>`: one task for each type, with its conversions
- `do_image_complete`: publishes in the deploy directory

## 20. Filesystem types

| Type | Use it for |
|---|---|
| `ext4` | eMMC, data partitions |
| `squashfs`, `erofs` | Read-only root filesystems |
| `ubi`, `ubifs` | Raw NAND, never eMMC |
| `tar`, `cpio` | Archives, initramfs |
| `wic` | A complete disk |

A conversion is a suffix: `ext4.zst`, `wic.bmap`.

## 20. Custom types and conversions

```bitbake
# classes-recipe/image_types_acme.bbclass
CONVERSIONTYPES += "acmehdr"
CONVERSION_CMD:acmehdr = "...${IMAGE_NAME}.${type}..."

IMAGE_CMD:etctar () {
    tar -C ${IMAGE_ROOTFS} \
        -cf ${IMGDEPLOYDIR}/${IMAGE_NAME}.etctar .${sysconfdir}
}
do_image_etctar[depends] += \
    "tar-replacement-native:do_populate_sysroot"
```

## 20. Initramfs

- An ordinary image recipe with a `cpio` type
- Needed for dm-verity, encryption, or slot selection
- `INITRAMFS_IMAGE` and `INITRAMFS_IMAGE_BUNDLE` go in a **configuration file**
- The kernel recipe reads them, not the image recipe
- Bundled, separate, or in a signed FIT image or UKI

## 20. Read-only root: where is the state?

| Lifetime | Mechanism |
|---|---|
| Until the next boot | `tmpfs`, `volatile-binds` |
| Across updates | Data partition |
| Changes to a shipped directory | `overlayfs` class |

- `/var/lib` on `volatile-binds` is lost at reboot
- An overlay hides the files of an update

> **Trainer:** Ask for the lifetime of each writable path of a real product. Most teams find one path that nobody has decided on.

## 21. The `.wks` file

```text
bootloader --ptable gpt

part --source bootimg_partition --fstype=vfat --label boot
     --active --align 4096 --fixed-size ${ACME_BOOT_SIZE}
part / --source rootfs --fstype=ext4 --label rootfs_a
     --align 4096 --fixed-size ${ACME_SLOT_SIZE}
part --source rootfs --fstype=ext4 --label rootfs_b
     --align 4096 --fixed-size ${ACME_SLOT_SIZE}
part /data --fstype=ext4 --label data --use-label
     --align 4096 --fixed-size ${ACME_DATA_SIZE}
```

Lines are split for the slide. In the file, each `part` is on one line.

## 21. Source plugins

| Plugin | Content |
|---|---|
| `rootfs` | Root filesystem directory |
| `bootimg_partition` | `IMAGE_BOOT_FILES` from the deploy directory |
| `bootimg_efi` | EFI system partition |
| `rawcopy` | One file, without a filesystem |

BitBake does not read the `.wks` file: declare `do_image_wic[depends]` yourself.

## 21. What changed in 6.0

- `wic` has its own repository and a recipe, `wic-native`
- Kickstart files of a layer are in `files/wic/`
- Plugins stay in `scripts/lib/wic/plugins/source/`
- Plugin names use underscores; hyphens are converted
- Inspect a disk with `fdisk -l` or `wic ls`

## 21. An A/B layout

![eMMC layout with A/B slots](../illustrations/i21.1-emmc-ab-layout.svg)

> **Trainer:** Explain why the kernel is inside each slot: a rollback must restore the kernel and its modules together. The slot size is a decision for the life of the product.

## 21. Block maps

- `IMAGE_FSTYPES = "wic.zst wic.bmap"`
- `sudo bmaptool copy <image>.wic.zst /dev/sdX`
- Writes and verifies only the blocks that contain data
- Skipped blocks keep their **old** content
- Run `blkdiscard` first if old data must disappear

## 21. Writing a plugin

- First choice: a recipe that deploys a file, plus `rawcopy`
- A plugin has no cache and no dependencies
- Subclass `SourcePlugin`, set `name`, implement `do_prepare_partition`
- Return the result in `part.source_file` and `part.size` (KiB)
- Raise `WicError` when an input is missing

## 22. Configuration fragments

```bash
bitbake-config-build list-fragments
bitbake-config-build enable-fragment machine/qemuarm64
bitbake-config-build enable-fragment distro/acme
bitbake-config-build enable-fragment meta-acme/ci/release
```

- Built-in fragments set `MACHINE` or `DISTRO`
- Others are files in `conf/fragments/` of a layer
- For optional settings only: mandatory policy belongs in the distro

## 22. Multiconfig

- One file for each configuration in `conf/multiconfig/`
- `BBMULTICONFIG = "mcu"` enables it
- Targets: `bitbake mc:mcu:acme-m4-firmware`
- Each configuration needs its own `TMPDIR`
- `mcdepends` gives an order, it copies nothing
- No dependency between configurations? Use separate CI jobs

## 22. Linux and a microcontroller core

{{diagram D22.1}}

## 22. Product variants

| What differs | Mechanism |
|---|---|
| The board | Machine and SoC include file |
| A hardware option | Device tree, chosen at boot |
| Packages | Image that requires a common image |
| Whole-system policy | Distro that requires a common distro |
| Branding | Data partition or one package |

Prefer detection at run time to a new build variant.

## Lab 8. Create a product layer and distro

- Create `meta-acme` with the distro `acme` and two images
- Compare the features before and after
- Validate the layer with `yocto-check-layer`
- Add an append file that disturbs other users, then correct it

**Result:** `yocto-check-layer` passes.

> **Trainer:** The build directory must not contain the layer during the check. This is the most frequent problem in the lab. Remind participants to keep the layer for Lab 9.

## Lab 9. Build an A/B disk image

- Write `acme-ab.wks.in` from a specification
- Put the kernel into each slot
- Check the partition table
- Start slot A and slot B in QEMU, through U-Boot

**Result:** the partition table matches the specification.

## Recap

- A layer has no effect until somebody selects it
- The distro is yours; Poky is a reference
- The machine states facts, the distro decides
- Development extends production, with the same binaries
- A/B slots are fixed, equal, and read-only
- Choose the mechanism by what differs, and never copy a file
