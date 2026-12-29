# Chapter 19. Machine configuration

A machine configuration tells the build system about one board: its CPU, kernel, bootloader, console, and storage. This chapter explains how to structure it so that a second board costs little, and how to judge the one that a vendor gives you.

## Objectives

After this chapter, you can:

- Read a machine file and name the consumer of each variable.
- Use machine features and overrides without tying recipes to a board name.
- Choose the right variable to add a package that the board needs.
- Structure SoC families with shared include files, and assess a vendor BSP.

## 19.1 Structure of a machine `.conf` file

`MACHINE` selects `conf/machine/${MACHINE}.conf`, which BitBake finds along `BBPATH`. The file should contain facts about the hardware, not policy.

```bitbake
# meta-acme-bsp/conf/machine/acme-gateway.conf
#@TYPE: Machine
#@NAME: ACME Gateway rev. B
#@DESCRIPTION: Industrial gateway with a quad Cortex-A53 SoC and 8 GB of eMMC

# 1. SoC: tune, common drivers, and overrides
require conf/machine/include/acme-soc.inc

# 2. Kernel
KERNEL_DEVICETREE = "acme/acme-gateway-revb.dtb"

# 3. Bootloader
UBOOT_MACHINE = "acme_gateway_defconfig"

# 4. Console: <baud rate>;<device>
SERIAL_CONSOLES = "115200;ttyS0"

# 5. What the board has
MACHINE_FEATURES = "ext2 usbhost vfat wifi"

# 6. What the board cannot run without, and what it can use
MACHINE_ESSENTIAL_EXTRA_RDEPENDS += "kernel-module-acme-pmic"
MACHINE_EXTRA_RRECOMMENDS += "linux-firmware-ath10k"

# 7. Artifacts for flashing
IMAGE_FSTYPES ?= "wic.zst wic.bmap"
WKS_FILE ?= "acme-gateway.wks.in"
```

| Variable | Read by |
|---|---|
| `KERNEL_IMAGETYPE`, `KERNEL_DEVICETREE` | The kernel classes (Chapter 24) |
| `UBOOT_MACHINE`, `SPL_BINARY`, `UBOOT_SUFFIX` | The U-Boot recipe (Chapter 23) |
| `SERIAL_CONSOLES` | The init system, to start a login prompt |
| `PREFERRED_PROVIDER_virtual/kernel` | BitBake, to choose the kernel recipe |
| `IMAGE_BOOT_FILES`, `WKS_FILE` | WIC (Chapter 21) |
| `EXTRA_IMAGEDEPENDS` | The image, to build artifacts that are not installed, such as the bootloader |

The comments that start with `#@` are read by tools and people, not by BitBake.

Keep these settings out of a machine file: `DISTRO`, `INIT_MANAGER`, `PACKAGE_CLASSES`, `DISTRO_FEATURES`, and `IMAGE_INSTALL`. The BSP would then impose a policy on every product that uses the board. Use weak assignments for values that a product may reasonably change, such as `IMAGE_FSTYPES`.

## 19.2 `MACHINE_FEATURES`, `COMBINED_FEATURES`, and `MACHINEOVERRIDES`

`MACHINE_FEATURES` states what the hardware has. `DISTRO_FEATURES` states what the product supports. Some functions need both, so OE-Core computes their intersection:

```bitbake
# meta/conf/bitbake.conf
COMBINED_FEATURES = "${@oe.utils.set_intersect('DISTRO_FEATURES', 'MACHINE_FEATURES', d)}"
```

A board with a Wi-Fi chip has `wifi` in `MACHINE_FEATURES`. If the distro opts out of `wifi`, `COMBINED_FEATURES` does not contain it, and the base package group does not install the Wi-Fi tools. The BSP stays truthful and the distro stays in control.

Machine features have a default list too. `MACHINE_FEATURES_DEFAULTS` contains `rtc` and `qemu-usermode`, and `MACHINE_FEATURES_OPTED_OUT` removes entries. For example, a board without a real-time clock opts out of `rtc`.

> **Legacy LTS (5.0):** The names were `MACHINE_FEATURES_BACKFILL` and `MACHINE_FEATURES_BACKFILL_CONSIDERED`. Yocto 6.0 rejects them.

`MACHINEOVERRIDES` is a colon-separated list of names that describe the machine, from the more general to the more specific. The machine itself is the last:

```bash
# In the build directory
bitbake-getvar --value MACHINEOVERRIDES
```

```text
qemuall:aarch64:qemuarm64
```

Every name is an override, in recipes and in the search path for `file://` sources. Because the last name wins, a value for the board replaces a value for the SoC, which replaces a value for the architecture:

```bitbake
EXTRA_OEMAKE:append:aarch64 = " NEON=1"      # any 64-bit Arm machine
SRC_URI:append:acme-soc = " file://dma.cfg"  # any board with this SoC
ACME_LED_COUNT:acme-gateway = "4"            # this board only
```

A recipe that uses machine-specific values must say so with `PACKAGE_ARCH = "${MACHINE_ARCH}"`. Otherwise two machines with the same tune produce different packages with the same architecture name, and they replace each other in the package feed. `yocto-check-layer` detects this in a BSP layer.

## 19.3 `MACHINE_ESSENTIAL_EXTRA_RDEPENDS` and related variables

Four variables add packages to images on behalf of the machine. They differ in two ways: how strict they are, and which images they reach.

| Variable | If the package is missing | Reaches |
|---|---|---|
| `MACHINE_ESSENTIAL_EXTRA_RDEPENDS` | The build fails | Images with `packagegroup-core-boot` |
| `MACHINE_ESSENTIAL_EXTRA_RRECOMMENDS` | The build continues | Images with `packagegroup-core-boot` |
| `MACHINE_EXTRA_RDEPENDS` | The build fails | Images with `packagegroup-base` |
| `MACHINE_EXTRA_RRECOMMENDS` | The build continues | Images with `packagegroup-base` |

Ask two questions:

1. Does the board boot without the package? If not, use an `ESSENTIAL` variable. A driver for the root storage is an example.
2. Can the package be absent for a valid reason? A `kernel-module-*` package does not exist if the kernel has the driver built in. Use `RRECOMMENDS` for modules, unless you control the kernel configuration.

`core-image-minimal` contains `packagegroup-core-boot` and not `packagegroup-base`. A Wi-Fi firmware listed in `MACHINE_EXTRA_RRECOMMENDS` is therefore absent from it, and this is a common source of "the driver works in one image only". The same applies to any custom image that installs just `packagegroup-core-boot`.

`EXTRA_IMAGEDEPENDS` is different: it builds and deploys something and installs nothing. Use it for bootloaders and flashing tools.

## 19.4 SoC families and shared include files

Do not copy a machine file to create the next board. Move what is common into include files:

```mermaid
classDiagram
    class gwb["acme-gateway.conf"] {
        KERNEL_DEVICETREE
        UBOOT_MACHINE
        MACHINE_FEATURES
    }
    class panel["acme-panel.conf"] {
        KERNEL_DEVICETREE
        UBOOT_MACHINE
        MACHINE_FEATURES
    }
    class soc["include/acme-soc.inc"] {
        SOC_FAMILY = acme-soc
        KERNEL_IMAGETYPE
        PREFERRED_PROVIDER_virtual/kernel
    }
    class fam["include/soc-family.inc"] {
        MACHINEOVERRIDES
    }
    class tune["arm/armv8a/tune-cortexa53.inc"] {
        DEFAULTTUNE
        TUNE_CCARGS
    }
    class arch["arm/arch-armv8a.inc"] {
        AVAILTUNES
    }
    class arm64["arm/arch-arm64.inc"] {
        TUNE_ARCH
        MACHINEOVERRIDES
    }
    gwb ..> soc : require
    panel ..> soc : require
    soc ..> fam : require
    soc ..> tune : require
    tune ..> arch : require
    arch ..> arm64 : require
```

*Figure D19.1. Machine, SoC, and tune include hierarchy.*

The two files at the top are yours, and so is the SoC file. The others come from OE-Core.

```bitbake
# meta-acme-bsp/conf/machine/include/acme-soc.inc

SOC_FAMILY = "acme-soc"
require conf/machine/include/soc-family.inc

DEFAULTTUNE ?= "cortexa53-crypto"
require conf/machine/include/arm/armv8a/tune-cortexa53.inc

KERNEL_IMAGETYPE ?= "Image"
PREFERRED_PROVIDER_virtual/kernel ?= "linux-acme"
PREFERRED_PROVIDER_virtual/bootloader ?= "u-boot"
EXTRA_IMAGEDEPENDS += "virtual/bootloader"
```

`soc-family.inc` adds the value of `SOC_FAMILY` to `MACHINEOVERRIDES`. Recipes then use `:acme-soc` for everything that depends on the chip, and a new board inherits these settings without a change in any recipe.

A **tune** selects compiler flags and the package architecture. `DEFAULTTUNE` must be one of `AVAILTUNES`. Boards with the same tune share packages and shared state, so a common tune for the product range reduces build time and test effort. For example, a tune for Cortex-A53 also runs on Cortex-A72. Measure before you accept a separate tune for a few percent of performance.

```bash
# In the build directory
bitbake-getvar --value AVAILTUNES
bitbake-getvar --value TUNE_CCARGS
bitbake-getvar --value TUNE_PKGARCH
```

> **Warning:** Set `DEFAULTTUNE` before the `require` line of the tune file, or with `=`. The tune file uses `?=`, so a weak assignment after it has no effect.

## 19.5 Assessing the quality of a vendor BSP

A vendor BSP starts your project and then limits it for years. Assess it before you choose the SoC, not after. A first review takes a few commands:

```bash
# In the vendor layer
grep -rn "LAYERSERIES_COMPAT" conf/layer.conf
git log -1 --format=%cd
find . -name '*.bbappend' | wc -l
grep -rnE '^(DISTRO|INIT_MANAGER|PACKAGE_CLASSES|IMAGE_INSTALL)' conf/

# In a build directory without the layer
yocto-check-layer --machines vendor-evk ../meta-vendor
```

| Question | Good sign | Warning sign |
|---|---|---|
| Does it support your release? | A maintained branch for each LTS | Compatibility edited by hand, no branch |
| Does it stay in its role? | `yocto-check-layer` passes | It ships a distro that you must use |
| How does it change OE-Core? | Append files with SoC overrides | Unconditional appends, or copies of core recipes |
| Which kernel is it based on? | An LTS version, with regular merges | A fixed version with thousands of private commits |
| How much is upstream? | The board boots with a mainline kernel | Nothing works without the vendor tree |
| Which binaries does it need? | Firmware with clear licenses | Prebuilt libraries tied to one C library or compiler |
| Who fixes a CVE? | Published advisories and dates | No answer |

Even a poor BSP can be used, if you isolate it:

- Use your own distro and images, never those of the vendor.
- Hide what you do not want with `BBMASK`, and record the reason for each entry.
- Create your own machine that includes the SoC file of the vendor. Do not edit the evaluation board.
- Pin the revision, and build with a new vendor release on a branch before you accept it.

Count the `BBMASK` entries, the local patches, and the private kernel commits, and follow these numbers over time. They measure the maintenance cost that Chapter 39 discusses.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| The build stops because `MACHINE` is invalid | The layer is missing, or the name is misspelled | Run `bitbake-layers show-machines` |
| `DEFAULTTUNE` has no effect | It is a weak assignment after the tune file | Move it above the `require` line |
| No login prompt on the serial port | Wrong device in `SERIAL_CONSOLES` | Compare with the `console=` argument of the kernel |
| Firmware is present in one image and absent in another | `MACHINE_EXTRA_*` needs `packagegroup-base` | Add the package to your own package group |
| `nothing provides kernel-module-x` during `do_rootfs` | The driver is built in, and the machine uses `RDEPENDS` | Use the `RRECOMMENDS` variable |
| Packages are rebuilt each time you change `MACHINE` | A recipe depends on the machine but keeps the tune architecture | Set `PACKAGE_ARCH = "${MACHINE_ARCH}"` |

## Summary

- A machine file states facts about a board. Policy belongs to the distro.
- `COMBINED_FEATURES` gives functions that both the board and the product support.
- `ESSENTIAL` variables reach every bootable image. The `EXTRA` variables need `packagegroup-base`.
- SoC include files and `SOC_FAMILY` overrides make the second board cheap.
- Assess a vendor BSP by its scope, its distance from upstream, and its support, then isolate it.

Practice with [Lab 11](../../labs/lab-11-bsp-layer/README.md), which creates a machine in a BSP layer.

## Review questions

1. A board has Bluetooth, but `packagegroup-base` does not install BlueZ. What do you check first?
2. Your image installs only `packagegroup-core-boot`. Which variable must the machine use to add a mandatory PMIC driver?
3. Two boards share a SoC. Where do you put a kernel configuration fragment that both need, and which override do you use?
4. Why is `MACHINE_ESSENTIAL_EXTRA_RDEPENDS += "kernel-module-foo"` risky in a BSP that supports several kernels?
5. A vendor asks you to build with `DISTRO = "vendor-distro"`. What is the risk, and what do you do?
