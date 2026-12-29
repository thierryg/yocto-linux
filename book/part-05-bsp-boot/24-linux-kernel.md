# Chapter 24. Linux kernel

The kernel is the recipe that a BSP owner changes most often. This chapter explains how OpenEmbedded assembles its configuration, how to add modules that live outside the kernel tree, how to pack the result in a FIT image, and how to choose a version you can maintain.

## Objectives

After this chapter, you can:

- Choose between `linux-yocto`, a vendor recipe, and your own kernel recipe.
- Change the kernel configuration with fragments, and prove that each option took effect.
- Package an external module and load it at boot.
- Build a FIT image with a separate recipe.
- Estimate the maintenance cost of a kernel version.

## 24.1 `linux-yocto` compared with a custom kernel recipe

`linux-yocto` is the reference kernel of the project. Release 6.0 provides version 6.18 in three recipes: `linux-yocto`, `linux-yocto-rt` for real-time systems, and `linux-yocto-tiny`. A fourth one, `linux-yocto-dev`, follows a newer kernel for development. The source is the stable kernel of kernel.org with a small set of patches. The configuration does not come from the kernel tree, but from a second repository, `yocto-kernel-cache`, that holds reusable fragments and BSP descriptions.

| Recipe | Source | Configuration | Fits |
|---|---|---|---|
| `linux-yocto` | Stable kernel, few patches | `yocto-kernel-cache` | QEMU, x86, and boards with good mainline support |
| Vendor recipe, such as `linux-raspberrypi` or `linux-imx` | Vendor tree, many patches | Defconfig in the tree | Bring-up, and hardware without mainline drivers |
| Your own recipe | Any Git tree | Your defconfig or fragments | A product that follows a stable or LTS kernel |

A recipe of your own needs little text when it uses the same classes:

```bitbake
# recipes-kernel/linux/linux-acme_6.18.bb
SUMMARY = "Linux kernel for the ACME gateways"
LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://COPYING;md5=6bc538ed5bd9a7fc9398086aedcd7e46"

require recipes-kernel/linux/linux-yocto.inc

LINUX_VERSION = "6.18.59"
LINUX_VERSION_EXTENSION = "-acme"
PV = "${LINUX_VERSION}+git"
SRCREV = "0123456789abcdef0123456789abcdef01234567"
SRC_URI = "git://git.example.com/linux-acme.git;protocol=https;branch=acme-6.18.y"

# Start from a defconfig of the kernel tree, and set the other options to their defaults
KBUILD_DEFCONFIG = "defconfig"
KCONFIG_MODE = "--alldefconfig"

SRC_URI += "file://acme-gw8.cfg"

COMPATIBLE_MACHINE = "^(acme-gw8)$"
```

Select it with `PREFERRED_PROVIDER_virtual/kernel = "linux-acme"` in the machine file. A recipe that requires `linux-yocto.inc` is skipped if it is not the selected provider.

## 24.2 `kernel.bbclass`, `kernel-yocto`, and `KBUILD_DEFCONFIG`

Two classes share the work:

- `kernel` builds, installs, packages, and deploys. It works with any kernel source and one `.config`.
- `kernel-yocto` adds what comes before: it checks out the right branch, applies patches with Git, and assembles the configuration from several sources.

`kernel` has some particularities that explain many surprises:

- The source is not in the `WORKDIR` of the recipe. It is in `tmp/work-shared/<machine>/kernel-source`, and external modules read the same tree.
- The build artifacts that external modules need go to `tmp/work-shared/<machine>/kernel-build-artifacts`. The task that puts them there, `do_shared_workdir`, has no shared state object. The first external module of a build directory therefore **compiles the kernel**, even when the kernel packages come from sstate.
- Each `.ko` file becomes a package, such as `kernel-module-softdog`. The package `kernel-modules` depends on all of them.
- `KERNEL_IMAGETYPE` selects the image format, for example `Image` on arm64. `KERNEL_IMAGETYPES` adds others.

The base configuration comes from one of three places:

| Source | How | Behavior |
|---|---|---|
| Kernel tree | `KBUILD_DEFCONFIG = "bcm2711_defconfig"` | The file is copied from `arch/<arch>/configs/` |
| Your layer | `SRC_URI += "file://defconfig"` | Dropped with a warning if `KBUILD_DEFCONFIG` is also set |
| `yocto-kernel-cache` | `KMACHINE` and `LINUX_KERNEL_TYPE` | The BSP description of `linux-yocto` |

`KCONFIG_MODE` decides what happens to the options that the base does not mention. With `--alldefconfig`, they take their Kconfig defaults. With `--allnoconfig`, they are off.

> **Warning:** When a defconfig is present and `KCONFIG_MODE` is not set, the class uses `allnoconfig`. A file made with `make savedefconfig` lists only the differences from the defaults, so most of the kernel disappears. Set `KCONFIG_MODE = "--alldefconfig"` for these files, which include all defconfigs of the kernel tree.

## 24.3 Configuration fragments, `.scc` files, and `do_kernel_configcheck`

A **fragment** is a file with the extension `.cfg` that holds a few options. It is the right unit of change: it says what you need, survives version upgrades, and can be reviewed.

```bitbake
# recipes-kernel/linux/linux-yocto_%.bbappend
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://watchdog.cfg"
```

```text
# files/watchdog.cfg
CONFIG_WATCHDOG=y
CONFIG_WATCHDOG_SYSFS=y
CONFIG_SOFT_WATCHDOG=m
# CONFIG_WATCHDOG_NOWAYOUT is not set
```

A **`.scc` file** describes a feature: it can include several fragments, patches, and other features. Use one when a set of options has a name and is shared between machines:

```text
# files/acme-kmeta/features/watchdog/watchdog.scc
define KFEATURE_DESCRIPTION "Watchdog support for the ACME gateways"
define KFEATURE_COMPATIBILITY all

kconf hardware watchdog.cfg
```

Declare the directory as kernel metadata, then select features by name:

```bitbake
SRC_URI += "file://acme-kmeta;type=kmeta;name=acme-kmeta;destsuffix=acme-kmeta"
KERNEL_FEATURES:append:acme-gw8 = " features/watchdog/watchdog.scc"
```

The word `hardware` is a classification, and it matters for the audit below. If a name in `KERNEL_FEATURES` does not exist, the build stops with `Feature '...' not found`.

```mermaid
flowchart TD
    A["KBUILD_DEFCONFIG<br/>or file://defconfig"] --> M
    B["BSP description<br/>KMACHINE + kernel type"] --> M
    C["file://*.cfg and *.scc<br/>in SRC_URI"] --> M
    D["KERNEL_FEATURES"] --> M
    M["do_kernel_metadata<br/>scc orders the fragments"] --> P["do_patch"]
    P --> F["do_kernel_configme<br/>merge_config.sh"]
    F --> G["do_configure<br/>make olddefconfig"]
    G --> H["Final .config in B"]
    H --> K["do_kernel_configcheck"]
    M -.->|"requested options"| K
    K -->|"value lost"| W["Warning"]
    K -->|"all present"| Z["do_compile"]
    W --> Z
```

*Figure D24.1. Assembly of the kernel configuration.*

The order in the figure matters: the last definition of an option wins. The class passes the base configuration first, then the files of `SRC_URI`, then `KERNEL_FEATURES`.

Kconfig is the final authority. If the dependencies of an option are not met, or its name does not exist, `olddefconfig` drops it **without an error**. The check task compares what you requested with the result:

```bash
# In the build directory
bitbake virtual/kernel -c kernel_configcheck -f
```

```text
WARNING: linux-yocto-6.18.59+git-r0 do_kernel_configcheck: [kernel config]: specified
values did not make it into the kernel's final configuration:

    [NOTE]: 'CONFIG_SOFT_WATCHDOG_PRETIMEOUT' last val (y) and .config val (n) do not match
...
        Parent dependencies are:
             WATCHDOG_PRETIMEOUT_GOV [n] WATCHDOG [y] SOFT_WATCHDOG [m]
```

> **Warning:** By default, this report leaves out options that are classified as non-hardware. A `.cfg` file that you add directly to `SRC_URI` belongs to that class, so a lost option of such a file produces no message. For every option that matters, use an `.scc` file with `kconf hardware`.

The variables below control the check:

| Variable | Default | Effect |
|---|---|---|
| `KMETA_AUDIT` | `yes` | Empty value: no check |
| `KCONF_AUDIT_LEVEL` | `1` | Report lost options, except non-hardware ones. With `2`, report all of them, including those of the BSP itself |
| `KCONF_BSP_AUDIT_LEVEL` | `0`, but `1` in `linux-yocto` | Above 0: also report invalid options. Above 2: also report options that are defined twice |
| `KMETA_AUDIT_WERROR` | Empty | Set to `1` to turn the warnings into an error |

Set `KMETA_AUDIT_WERROR = "1"` in CI, together with fragments that are classified as hardware. A security option that vanished during an upgrade must break the build. Do not combine it with level `2`: `linux-yocto` for `qemuarm64` then fails because of its own fragments.

To find an option, use the interactive tools, then keep only the difference:

```bash
bitbake virtual/kernel -c menuconfig
bitbake virtual/kernel -c diffconfig     # writes fragment.cfg in the WORKDIR
```

`do_diffconfig` prints the path of the file. Copy the useful lines to your layer, and remove the options that Kconfig selected by itself.

## 24.4 Out-of-tree modules, module packaging, and autoloading

An external module has its own recipe and inherits `module`. The makefile is the usual one, but it must take the kernel path from `KERNEL_SRC` and provide a `modules_install` target:

```makefile
obj-m := training_beat.o

all:
	$(MAKE) -C $(KERNEL_SRC) M=$(CURDIR)

modules_install:
	$(MAKE) -C $(KERNEL_SRC) M=$(CURDIR) modules_install
```

```bitbake
SUMMARY = "Kernel module that counts periodic beats"
LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/GPL-2.0-only;md5=801f80980d171dd6425610833a22dbe6"

inherit module

SRC_URI = "file://Makefile file://training_beat.c"
S = "${UNPACKDIR}"

KERNEL_MODULE_AUTOLOAD += "training_beat"
KERNEL_MODULE_PROBECONF += "training_beat"
module_conf_training_beat = "options training_beat interval=2"

# Name that images and other recipes use
RPROVIDES:${PN} += "kernel-module-training-beat"
```

**Package names.** The class `kernel-module-split` creates one package for each `.ko` file. Its name contains the module name, with underscores replaced by hyphens, and the kernel version: `kernel-module-training-beat-6.18.59-yocto-standard`. The package also provides the short name `kernel-module-training-beat`. Use the short name in images. The package `training-beat` is empty and depends on all modules of the recipe.

BitBake needs the line `RPROVIDES` to use the short name for an external module. The packages are split during the build, but BitBake selects the recipe before it. The kernel recipe claims every name that begins with `kernel-module-`, in `PACKAGES_DYNAMIC`. Without the line, BitBake connects the short name to the kernel recipe. The image then fails in `do_rootfs`, although the package exists in `tmp/`.

**Autoloading.** A driver for a device that the kernel can enumerate (USB, PCI, device tree) needs nothing: udev loads it from the module alias. For the others, `KERNEL_MODULE_AUTOLOAD` writes a file in `modules-load.d/`. The list contains module names, and the variable must be visible **in the recipe that builds the module**. For a module of the kernel tree, such as `softdog`, set it in the kernel append file or in the machine file, not in the image.

**Installing.** A module that the board needs belongs to the machine: add it to `MACHINE_EXTRA_RRECOMMENDS`, or to `MACHINE_ESSENTIAL_EXTRA_RRECOMMENDS` if the board cannot boot without it. A recommendation is better than a hard dependency here, because the package does not exist when the option is built in with `=y`.

**Dependencies between modules.** Suppose that module B uses symbols of the external module A. The recipe name of A must start with `kernel-module-`, and the recipe of B adds that name to `DEPENDS`. The class then passes the `Module.symvers` file of A to the build of B.

> **Note:** External modules follow the kernel version. Each kernel update can break them, and nobody upstream fixes them for you. Count the time for this in the maintenance budget, or send the driver upstream.

## 24.5 FIT images with `kernel-fit-image`

A FIT (Flattened Image Tree) image is one file that contains a kernel, device trees, and optionally an initramfs, a U-Boot script, and other firmware. Its **configurations** say which images go together. U-Boot checks the hash of each image, and can check a signature on a configuration.

```mermaid
classDiagram
    direction TB
    class root["/ : FIT root"] {
        description = "Kernel fitImage for ..."
        #address-cells = 1
    }
    class kernel["kernel-1 : image"] {
        type = kernel
        compression = gzip
        load = 0x40400000
        hash-1 : sha256
    }
    class fdta["fdt-acme-gw8.dtb : image"] {
        type = flat_dt
        hash-1 : sha256
    }
    class fdtb["fdt-acme-gw8-lite.dtb : image"] {
        type = flat_dt
        hash-1 : sha256
    }
    class rd["ramdisk-1 : image"] {
        type = ramdisk
        hash-1 : sha256
    }
    class confa["conf-acme-gw8.dtb : configuration"] {
        kernel = kernel-1
        fdt = fdt-acme-gw8.dtb
        ramdisk = ramdisk-1
        signature-1 : sha256,rsa2048
    }
    class confb["conf-acme-gw8-lite.dtb : configuration"] {
        kernel = kernel-1
        fdt = fdt-acme-gw8-lite.dtb
        ramdisk = ramdisk-1
        signature-1 : sha256,rsa2048
    }
    root *-- confa
    root *-- confb
    confa --> kernel
    confa --> fdta
    confa --> rd
    confb --> kernel
    confb --> fdtb
    confb --> rd
```

*Figure D24.2. Content of a FIT image for two boards, with a signature on each configuration.*

In release 6.0, the kernel recipe does not build the FIT image. A second recipe does, from the files that the kernel deploys. An initramfs change then no longer rebuilds the kernel. The recipe `linux-yocto-fitimage` is the example for `linux-yocto`:

```bitbake
# conf/machine/acme-gw8.conf
# Deploy the raw kernel, linux.bin, for the FIT recipe
KERNEL_CLASSES += "kernel-fit-extra-artifacts"

# Install the FIT image in /boot instead of the plain kernel image
RRECOMMENDS:${KERNEL_PACKAGE_NAME}-base = ""
MACHINE_ESSENTIAL_EXTRA_RDEPENDS += "linux-yocto-fitimage"

# Images wait for the FIT recipe
KERNEL_DEPLOY_DEPEND = "linux-yocto-fitimage:do_deploy"

# Where U-Boot copies the kernel
UBOOT_LOADADDRESS = "0x40400000"
UBOOT_ENTRYPOINT = "0x40400000"

INITRAMFS_IMAGE = "acme-initramfs"
```

```bash
bitbake linux-yocto-fitimage
# In tmp/deploy/images/<machine>/
dumpimage -l fitImage        # from the u-boot-tools package of the host
```

For your own kernel, copy this recipe next to the kernel recipe. It has a few lines, because the class does the work. The deployed file `fit-image.its` shows the exact description that `mkimage` received. Read it first when a boot fails.

| Variable | Use |
|---|---|
| `FIT_CONF_DEFAULT_DTB` | Device tree of the default configuration. Otherwise, the first one |
| `FIT_CONF_PREFIX` | Prefix of the configuration names, `conf-` by default |
| `FIT_KERNEL_COMP_ALG` | Compression of the kernel, `gzip` by default |
| `FIT_ADDRESS_CELLS` | Set to `2` for 64-bit load addresses |
| `UBOOT_SIGN_ENABLE`, `UBOOT_SIGN_KEYDIR`, `UBOOT_SIGN_KEYNAME` | Signature, see [Chapter 36](../part-08-security-compliance/36-verified-boot.md) |

> **Legacy LTS (5.0):** In Scarthgap, the class `kernel-fitimage` builds the FIT image in the kernel recipe, with `KERNEL_IMAGETYPE = "fitImage"`. That class no longer exists in 6.0, and the kernel class reports an error if `KERNEL_IMAGETYPES` contains `fitImage`.

## 24.6 Rust support in the kernel

The kernel accepts drivers written in Rust. OpenEmbedded treats Rust as a kernel feature that is off by default:

```bitbake
# conf/machine/acme-gw8.conf or the distro configuration
KERNEL_FEATURES:append:pn-linux-yocto = " rust"
```

The word `rust` has three effects. The recipe inherits `kernel-yocto-rust`, which adds `rust-native`, `clang-native`, and `bindgen-cli-native` to the dependencies. The configuration includes the feature `features/kernel-rust/kernel-rust.scc`. The task `do_kernel_configme` runs `make rustavailable`, which stops the build if the tools do not match what the kernel expects.

For an external module in Rust, inherit `module-rust` instead of `module`. The recipe is skipped if `rust` is not in the `KERNEL_FEATURES` that this recipe sees, so set the variable globally and without the `pn-` override if you use such modules. The layer `meta-skeleton` contains an example, `rust-out-of-tree-module`.

Before you decide, count the cost. The build needs LLVM and a Rust compiler, `ccache` is disabled for the kernel, and the internal Rust interfaces of the kernel change even faster than the C ones. Today, the reason to enable Rust is a driver that you need and that is written in Rust.

## 24.7 Choosing a kernel version: vendor, stable, or LTS, and the maintenance cost of each

| Choice | Advantage | Cost |
|---|---|---|
| Vendor kernel | All hardware works on day one, with vendor support | Security fixes arrive late or stop, and moving thousands of patches to a new version is your problem |
| Latest stable | Newest drivers and fixes | A new major version every 9 to 10 weeks, and support ends soon after the next one |
| LTS (longterm) | Fixes for years without new features | Hardware support is frozen, and a migration is due before the end of life |
| `linux-yocto` | Follows an LTS and is updated in each point release | You depend on the project calendar, and BSP coverage is limited |

A few facts help to plan. According to kernel.org in December 2026, versions 6.12 and 6.18 are maintained until December 2028. Wrynose is supported until April 2030. A product that keeps 6.0 for its whole life must therefore either change kernel version or maintain 6.18 itself for the last sixteen months.

> **Legacy LTS (5.0):** Scarthgap ships `linux-yocto` 6.6, with a projected end of life in December 2027, four months before the end of Scarthgap itself.

Practical rules:

1. **Prefer the kernel with the fewest patches that supports your hardware.** Count them with `git rev-list --count v6.18..HEAD`. This number predicts the cost of each update.
2. **Merge every stable release of your branch, or have a process that decides.** The kernel project assigns CVE identifiers to a very large number of fixes. Analyzing each one costs more than the update. [Chapter 34](../part-08-security-compliance/34-vulnerability-management.md) covers this topic.
3. **Keep the user space independent of the kernel version.** `linux-libc-headers` sets the kernel API that the C library sees. Do not replace it to match a vendor kernel.
4. **Write down the reason for each local patch**, with an `Upstream-Status` tag. Patches without a reason are the ones nobody dares to drop.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| An option of a fragment is missing in `/proc/config.gz` | Unmet dependency or wrong name | Classify the fragment as hardware, run `do_kernel_configcheck`, then read the parent dependencies in the warning |
| A tiny kernel that does not boot after adding a defconfig | `savedefconfig` file with the `allnoconfig` mode | Set `KCONFIG_MODE = "--alldefconfig"` |
| `Package Version (...) does not match of kernel being built` | `PV` and the version in the kernel makefile differ | Update `LINUX_VERSION`, which sets `PV`, together with `SRCREV` |
| `version magic ... should be ...` when loading a module | Image and module from different kernel builds | Update both. Do not mix a new kernel with old module packages |
| The module is installed but not loaded | `KERNEL_MODULE_AUTOLOAD` set in the wrong recipe, or wrong name | Check `modules-load.d/` in the package with `oe-pkgdata-util list-pkg-files` |
| `Couldn't find anything to satisfy 'kernel-module-...'` in `do_rootfs`, for an external module | The recipe does not declare the name, so BitBake looks for it in the kernel | Add `RPROVIDES:${PN} += "kernel-module-..."` |
| `Nothing RPROVIDES 'kernel-module-...'` | The option is `=y` or not set | Use `RRECOMMENDS`, or fix the configuration |
| `fitImage is no longer supported as a KERNEL_IMAGETYPE(S)` | Machine file written for 5.2 or older | Move to a FIT recipe |

## Summary

- `kernel` builds, and `kernel-yocto` assembles sources and configuration. Most vendor recipes use both.
- Fragments state what you need. `do_kernel_configcheck` proves that you got it, if the fragment is classified as hardware.
- An external module is a normal recipe with special package names, and it makes BitBake compile the kernel locally.
- FIT images come from a recipe of their own since release 5.3.
- The real price of a kernel is its number of local patches multiplied by the number of updates.

Practice with [Lab 10](../../labs/lab-10-kernel-module/README.md).

## Review questions

1. You add `CONFIG_FOO=y` to a fragment, and the build succeeds, but the option is not in the final configuration. Name two causes and the task that reports them. When does this task stay silent?
2. A colleague exports a configuration with `make savedefconfig`, adds it as `file://defconfig`, and the board no longer boots. What happened?
3. All packages of an image come from shared state, except one external module. Why does BitBake compile the kernel?
4. An image recipe sets `KERNEL_MODULE_AUTOLOAD += "softdog"`, and nothing happens. Why, and where does the line belong?
5. What is the advantage of a FIT recipe that is separate from the kernel recipe?
6. Your vendor offers a 6.6 kernel with 4,000 patches, and mainline 6.18 supports all but one of your peripherals. Which criteria decide?
