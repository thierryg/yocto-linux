# Chapter 22. Configuration at scale

One product with one image needs one configuration. A product range needs several boards, build types, and processors, and the naive answer is to copy files. This chapter presents the tools that avoid the copies: fragments, multiconfig, and a clear place for each variation.

## Objectives

After this chapter, you can:

- Use and write configuration fragments.
- Build for several configurations in one BitBake run, with dependencies between them.
- Put the firmware of a microcontroller core in a Linux image.
- Choose the right mechanism for a product variant.

## 22.1 Built-in and custom configuration fragments, and `bitbake-config-build`

A fragment is a small configuration file in a layer that a user enables by name. It replaces the instructions of the type "add these lines to your `local.conf`". The lines are now versioned, reviewed, and the same for everybody.

```bash
# In the build directory
bitbake-config-build list-fragments
bitbake-config-build enable-fragment machine/qemuarm64 distro/acme
bitbake-config-build disable-fragment distro/acme
```

The list of enabled fragments is stored in `conf/toolcfg.conf`, in the variable `OE_FRAGMENTS`. There are two kinds:

| Kind | Name | Effect |
|---|---|---|
| Built-in | `machine/<name>`, `distro/<name>` | Sets `MACHINE` or `DISTRO`; no file is needed |
| File | `<collection>/<path>` | Includes `conf/fragments/<path>.conf` of the layer with this collection name |

A custom fragment needs a summary and a description. BitBake stops if one of them is missing.

```bitbake
# meta-acme/conf/fragments/ci/release.conf  ->  meta-acme/ci/release
BB_CONF_FRAGMENT_SUMMARY = "Settings of an official release build"
BB_CONF_FRAGMENT_DESCRIPTION = "Records the build history, and refuses \
sources that are not on the ACME mirror."

INHERIT += "buildhistory"
BUILDHISTORY_COMMIT = "1"
BB_FETCH_PREMIRRORONLY = "1"
```

BitBake reads fragments after `local.conf`, and before the machine and the distro. A fragment can therefore set `MACHINE`, and it can give a value that the distro takes as a default with `?=`. It cannot see variables that the distro defines later.

> **Warning:** If `local.conf` assigns `MACHINE` with `=`, the built-in fragment `machine/<name>` is a fatal error, because BitBake cannot know which one you want. Use `??=` in `local.conf`, or no assignment at all.

Good uses for fragments are CI settings, access to mirrors, and debug options. A setting that all builds need is not a fragment: put it in the distro. A user who can disable something will do so.

> **Legacy LTS (5.0):** Fragments do not exist. Teams use `require` lines in `local.conf`, templates in `conf/templates/`, or additional files on the BitBake command line with `-R`.

## 22.2 Multiconfig builds and `mcdepends`

Normally, one BitBake run has one `MACHINE` and one `DISTRO`. With multiconfig, one run has several complete configurations. Each one is a file in `conf/multiconfig/`, in the build directory or in a layer:

```bitbake
# conf/multiconfig/panel.conf
MACHINE = "acme-panel"
DISTRO = "acme"
TMPDIR .= "-${BB_CURRENT_MC}"
```

```bitbake
# conf/local.conf: enable the additional configurations
BBMULTICONFIG = "panel factory"
```

The configuration of `local.conf` still exists: it is the default one, with an empty name. Give each configuration its own `TMPDIR`. Without it, two configurations write the same work and deploy directories.

```bash
# In the build directory
bitbake acme-image                               # default configuration only
bitbake mc:panel:acme-image                      # one configuration
bitbake acme-image mc:panel:acme-image           # both, in one run
bitbake -e mc:panel:acme-image | grep ^MACHINE=
```

A task can wait for a task of another configuration. The flag is `mcdepends`, and the value has five fields:

```bitbake
# mc:<from>:<to>:<recipe>:<task>   (an empty name is the default configuration)
do_image[mcdepends] = "mc::rescue:acme-rescue-image:do_image_complete"
```

The dependency gives an **order** only. It does not copy a file, and it does not add anything to the sysroot. The task must read the result from the deploy directory of the other configuration. For an initramfs, the kernel classes do this for you: set `INITRAMFS_MULTICONFIG` and `INITRAMFS_DEPLOY_DIR_IMAGE`.

Points to consider before you adopt multiconfig:

- BitBake parses all recipes once for each configuration. Parse time and memory grow with the number of configurations.
- The configurations share `SSTATE_DIR` and `DL_DIR`. But if two configurations need the same object that is not in the cache, one run can build it twice.
- If the configurations do not depend on each other, separate CI jobs with a common cache are simpler, and one failure does not stop the others.

Use multiconfig when one configuration needs the output of another. That is the subject of the next section.

## 22.3 Heterogeneous SoCs: Linux on application cores with an RTOS on a microcontroller core

Many SoCs combine Cortex-A cores with a Cortex-M or Cortex-R core. The small core handles real-time work, and Linux loads its firmware with the remoteproc framework. The firmware needs another CPU tune and another C library, so it needs another configuration.

```mermaid
flowchart TB
    subgraph RUN["One BitBake run"]
        subgraph A["Default configuration"]
            AM["MACHINE acme-gateway<br/>Cortex-A53, glibc"]
            IMG["acme-image"]
            PKG["acme-m4-firmware-bin<br/>installs the ELF file"]
        end
        subgraph M["Configuration mcu"]
            MM["MACHINE acme-gateway-m4<br/>Cortex-M4, newlib"]
            FW["acme-m4-firmware<br/>do_deploy"]
        end
    end
    CACHE["Shared SSTATE_DIR<br/>and DL_DIR"]
    MM --> FW
    AM --> IMG
    PKG --> IMG
    FW -- "mcdepends +<br/>deploy directory" --> PKG
    A --- CACHE
    M --- CACHE
```

*Figure D22.1. Multiconfig build of a heterogeneous SoC.*

The machine of the small core describes a CPU without Linux:

```bitbake
# meta-acme-bsp/conf/machine/acme-gateway-m4.conf
#@TYPE: Machine
#@NAME: Cortex-M4 core of the ACME Gateway

require conf/machine/include/arm/armv7m/tune-cortexm4.inc
PREFERRED_PROVIDER_virtual/kernel = "linux-dummy"
MACHINE_FEATURES = ""
```

```bitbake
# meta-acme-bsp/conf/multiconfig/mcu.conf
MACHINE = "acme-gateway-m4"
TCLIBC = "newlib"
TMPDIR .= "-${BB_CURRENT_MC}"
```

On the Linux side, a small recipe takes the deployed file and packages it. The image then installs a normal package, with a version and a license:

```bitbake
# meta-acme-bsp/recipes-firmware/acme-m4-firmware/acme-m4-firmware-bin.bb
SUMMARY = "Cortex-M4 firmware of the ACME Gateway, packaged for Linux"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

COMPATIBLE_MACHINE = "acme-gateway$"
PACKAGE_ARCH = "${MACHINE_ARCH}"

MCU_DEPLOY_DIR = "${TOPDIR}/tmp-mcu/deploy/images/acme-gateway-m4"

# Order: build the firmware in the other configuration first.
do_install[mcdepends] = "mc::mcu:acme-m4-firmware:do_deploy"
do_install() {
    install -D -m 0644 ${MCU_DEPLOY_DIR}/acme-m4.elf \
        ${D}${nonarch_base_libdir}/firmware/acme-m4.elf
}

FILES:${PN} = "${nonarch_base_libdir}/firmware"

# This is a Cortex-M binary: do not strip it, and do not check its architecture.
INHIBIT_PACKAGE_STRIP = "1"
INHIBIT_PACKAGE_DEBUG_SPLIT = "1"
INSANE_SKIP:${PN} += "arch"
```

How you build the firmware depends on the RTOS. A simple program can use the `newlib` or `picolibc` toolchain of OE-Core, and the class `baremetal-image` helps for programs that also run in QEMU. A Zephyr project has its own build system; the community layer `meta-zephyr` integrates it. If another team owns the firmware and releases it separately, do not build it here. Package its binary release, and avoid multiconfig.

Treat the two programs as one version. The message format between the cores, the reserved memory in the device tree, and the resource table of the firmware must match. Ship both in the same A/B slot, so that an update or a rollback changes them together.

> **Note:** Check early whether the firmware must start before Linux. In that case the bootloader loads it, and it belongs in the boot chain (Chapter 23) instead of `/lib/firmware`.

## 22.4 Product variants without copy and paste

Each variation has a natural mechanism. Before you add a file, ask what actually differs:

| What differs | Mechanism | Example |
|---|---|---|
| The board | A machine that includes the shared SoC file | `acme-gateway`, `acme-panel` |
| A small hardware option | One device tree or overlay for each option, chosen at boot | With or without a modem |
| Installed packages | An image that requires a common image | `acme-image-lite` |
| Policy for the whole system | A distro that requires a common distro | `acme-factory` |
| A setting of a build, not of the product | A fragment | CI mirror, debug options |
| Customer branding or data | Configuration in the data partition, or one package for each customer | Logo, default server |

Rules that keep the number of variants low:

1. **Prefer runtime over build time.** One image that detects the option is tested once. Two images are tested twice, and the wrong one is installed one day.
2. **Extend, never copy.** A variant contains only `require` and its differences. If a variant file is long, the common part is in the wrong place.
3. **Do not multiply distros.** A new distro name changes `DISTROOVERRIDES`, and usually signatures, so less of the cache is reused.
4. **Do not test the product name in recipes.** Code such as `if MACHINE == ...` spreads. Define a feature and test the feature:

```bitbake
# conf/machine/acme-panel.conf
MACHINE_FEATURES += "acme-display"
```

```bitbake
# In a recipe or a package group
RDEPENDS:${PN} += "${@bb.utils.contains('MACHINE_FEATURES', 'acme-display', 'acme-hmi', '', d)}"
PACKAGE_ARCH = "${MACHINE_ARCH}"
```

In a package group, set `PACKAGE_ARCH` before `inherit packagegroup`. The class reads it at that point.

Every supported combination needs a name and a CI job. A combination without a job does not work; you just do not know it yet. Write the list down as a matrix of machine, distro, and image, and delete a line when its product ends.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `A builtin fragment ... is used while MACHINE has already got an assignment` | `local.conf` assigns the variable with `=` | Remove the assignment |
| A fragment is not in the list | Wrong directory, or the layer is not enabled | Check `conf/fragments/` and `bblayers.conf` |
| `referenced in multiconfig dependency ... but not enabled in BBMULTICONFIG` | The configuration is not listed | Add it to `BBMULTICONFIG` |
| Strange failures or overwritten files with multiconfig | The configurations share a `TMPDIR` | Set `TMPDIR` in each file |
| The firmware package contains an old binary | No `mcdepends` on the task that reads it | Add the flag to `do_install` |
| The `arch` QA test fails for the firmware | The file is for another CPU | Add `INSANE_SKIP`, for this package only |

## Summary

- A fragment is an optional, named, and versioned piece of configuration. Mandatory policy stays in the distro.
- Multiconfig builds several configurations in one run. Use it when one needs the output of another.
- `mcdepends` orders tasks between configurations; the files go through the deploy directory.
- The firmware of a microcontroller core becomes a normal package of the Linux image.
- Choose the mechanism by what differs, and prefer detection at run time to a new build variant.

## Review questions

1. When is a setting a fragment, and when does it belong in the distro?
2. Two products have different machines and no dependency between them. Is multiconfig a good choice for CI?
3. What does `do_install[mcdepends] = "mc::mcu:acme-m4-firmware:do_deploy"` guarantee, and what does it not do?
4. Why does each multiconfig file set `TMPDIR`?
5. Marketing wants three versions of an image that differ only by a logo. What do you propose?
