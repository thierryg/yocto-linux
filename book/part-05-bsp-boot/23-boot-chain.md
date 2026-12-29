# Chapter 23. Boot chain

A board boots through several programs that run before Linux, each one loaded and checked by the previous one. This chapter names these stages, shows which recipe builds each of them, and explains where the results must go on the boot media.

## Objectives

After this chapter, you can:

- Name the boot stages of an Arm SoC and of an x86 machine, and say what each one does.
- Configure U-Boot for several boot media from one machine file.
- Bring vendor firmware into a build and place the boot image at the offset the ROM expects.
- Choose between a boot script, extlinux, and a UEFI boot flow.

## 23.1 ROM code, SPL, TF-A, OP-TEE, and U-Boot on Arm; UEFI on x86

After reset, the processor runs code from a ROM inside the SoC. This code is small, cannot be updated, and knows only a few boot devices. External DRAM does not work yet, so the first program it loads must fit in the internal SRAM. That constraint is the reason for the chain of loaders.

On a 64-bit Arm SoC, the stages run at different exception levels:

| Stage | Name in TF-A | Exception level | Job |
|---|---|---|---|
| ROM code | BL1, or outside TF-A | EL3 | Select the boot device, load the first stage, check its signature if fuses require it |
| First-stage loader | BL2, or U-Boot SPL | EL3 | Initialize clocks and DRAM, load the next images |
| TF-A runtime | BL31 | EL3 | Stay resident, serve PSCI calls: CPU power, suspend, and reset |
| OP-TEE | BL32 | Secure EL1 | Run trusted applications, hold keys. Optional |
| U-Boot | BL33 | EL2 | Find, load, and start the kernel |
| Linux | | EL2, then EL1 | On a CPU without VHE, only the KVM code stays in EL2 |

Two families exist. In the first one, **TF-A** (Trusted Firmware-A) provides the first stage as BL2, and packs the later stages in a FIP (Firmware Image Package). STM32MP and Arm reference platforms work this way. In the second one, **U-Boot SPL** (Secondary Program Loader) initializes the DRAM and loads a FIT image that holds BL31, OP-TEE, and U-Boot. NXP i.MX 8M and most Rockchip boards work this way.

```mermaid
sequenceDiagram
    participant R as ROM code
    participant S as SPL
    participant A as BL31 + OP-TEE
    participant U as U-Boot
    participant K as Linux
    Note over R: Power on, EL3, SRAM only
    R->>S: Load from the boot device and jump
    Note over S: Initialize clocks and DRAM
    S->>S: Load the FIT image with<br/>BL31, OP-TEE, and U-Boot
    S->>A: Jump
    A->>A: Start OP-TEE in<br/>the secure world
    A->>U: Enter the normal world, EL2
    U->>U: Load kernel, device tree,<br/>and initramfs
    U->>K: Jump with the device tree address
    K->>A: PSCI: start the other CPUs
    K->>K: Probe drivers, mount<br/>the root filesystem
    Note over K: Execute /sbin/init, PID 1
```

*Figure D23.1. From power-on to user space on a 64-bit Arm SoC with SPL.*

BL31 stays in memory after Linux starts. A kernel that boots with one CPU, or that hangs at reboot, often has a firmware problem and not a kernel problem.

The Raspberry Pi 4 follows neither family. Its ROM loads a bootloader from an SPI EEPROM, which loads `start4.elf` from a FAT partition. This VideoCore firmware reads `config.txt`, prepares the device tree, and starts U-Boot or the kernel directly.

On x86, the platform firmware implements **UEFI**. It initializes the DRAM and the buses, then starts an EFI application from the EFI System Partition, which is a FAT partition. OpenEmbedded supports two boot managers through `EFI_PROVIDER`: `grub-efi` and `systemd-boot`. The `uki` class goes further: it packs the kernel, the initramfs, and the command line in one EFI binary, a Unified Kernel Image, that can be signed as a whole.

U-Boot also implements a large part of UEFI, so an Arm board can use the same boot flow as a PC.

## 23.2 U-Boot recipes: `UBOOT_CONFIG` flags, `UBOOT_CONFIG_FRAGMENTS`, and environment handling

OE-Core 6.0 provides U-Boot 2026.01 in `recipes-bsp/u-boot/`. Vendors usually ship their own recipe that also provides `virtual/bootloader`. A machine selects one with `PREFERRED_PROVIDER_virtual/bootloader`.

The simplest configuration names one defconfig:

```bitbake
# conf/machine/acme-gw8.conf
PREFERRED_PROVIDER_virtual/bootloader = "u-boot"
UBOOT_MACHINE = "acme_gw8_defconfig"
EXTRA_IMAGEDEPENDS += "virtual/bootloader"
```

When one machine needs several builds of U-Boot, for example one per boot medium, use `UBOOT_CONFIG` instead. Each key selects a set of flags:

```bitbake
UBOOT_CONFIG ??= "sd emmc"

# Defconfig of each build, from configs/ in the U-Boot source tree
UBOOT_CONFIG[sd] = "acme_gw8_defconfig"
UBOOT_CONFIG[emmc] = "acme_gw8_defconfig"

# Fragments from the same directory, applied on top of the defconfig
UBOOT_CONFIG_FRAGMENTS[emmc] = "acme-emmc-boot.config"

# Build output to deploy, instead of u-boot.bin
UBOOT_CONFIG_BINARY[sd] = "flash.bin"
UBOOT_CONFIG_BINARY[emmc] = "flash.bin"
```

These rules apply:

- `UBOOT_MACHINE` and `UBOOT_CONFIG` exclude each other. If both are set, or none is, the recipe is skipped.
- The deployed files carry the key: `u-boot.bin-sd`, `u-boot.bin-emmc`. The name stays the same when `UBOOT_CONFIG_BINARY` selects another file, so here `u-boot.bin-sd` holds the content of `flash.bin`. The link without a suffix points to the last key of the list, so do not use it in a kickstart file.
- `UBOOT_CONFIG_MAKE_OPTS[key]` adds options to `make`, and `UBOOT_CONFIG_IMAGE_FSTYPES[key]` adds image types.

> **Legacy LTS (5.0):** Older machine files put everything in one flag: `UBOOT_CONFIG[sd] = "config,images,binary"`. Release 6.0 still accepts this form and prints a deprecation warning with the replacement lines. The class announces its removal after 6.0.

There are two kinds of fragments, and they come from different places:

| Mechanism | Location of the file | Scope |
|---|---|---|
| `UBOOT_CONFIG_FRAGMENTS[key]`, `UBOOT_FRAGMENTS` | U-Boot source tree, `configs/*.config` | One build, or all builds |
| `file://name.cfg` in `SRC_URI` | Your layer | All builds |

A `.cfg` file in an append file is the least intrusive way to change an option:

```bitbake
# recipes-bsp/u-boot/u-boot_%.bbappend
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI:append:acme-gw8 = " file://bootdelay.cfg"
```

**Environment.** U-Boot starts with a default environment that is compiled in. A saved environment on the boot medium replaces it if its checksum is valid. Three points matter for a product:

- Keep the product logic in the default environment, under version control. A saved environment then holds only state, such as the active slot and a boot counter.
- To change the environment from Linux, install `libubootenv`, which provides `fw_printenv` and `fw_setenv`. It reads `/etc/fw_env.config`. If you add this file to the `SRC_URI` of U-Boot, the recipe packages it in `u-boot-env`. Its offsets must match `CONFIG_ENV_OFFSET` and `CONFIG_ENV_SIZE`.
- The recipe also deploys the default environment as a text file, `u-boot-initial-env`. With `UBOOT_INITIAL_ENV_BINARY = "1"` and `UBOOT_INITIAL_ENV_BINARY_SIZE`, it builds a binary image that a factory tool can write directly.

> **Warning:** An environment that anyone can write is a way around a signed boot. Chapter 36 shows how to limit the variables that U-Boot accepts from storage.

## 23.3 Packaging firmware and SoC-specific boot images

A boot image is assembled from the outputs of several recipes:

```mermaid
flowchart TD
    subgraph SRC["Recipes"]
        T["trusted-firmware-a<br/>(meta-arm)"]
        O["optee-os<br/>(meta-arm)"]
        V["Vendor firmware<br/>DRAM training, SCP"]
        U["u-boot<br/>(OE-Core or vendor)"]
        L["virtual/kernel"]
    end
    T -->|bl31.bin| U
    O -->|tee.bin| U
    V -->|"*.bin"| U
    U -->|"flash.bin:<br/>SPL + FIT"| D["DEPLOY_DIR_IMAGE"]
    L -->|"Image, *.dtb"| D
    D --> W["wic, with a<br/>kickstart file"]
    W --> I["Disk image"]
```

*Figure D23.2. Boot firmware artifacts and the recipes that build them.*

OE-Core has no TF-A or OP-TEE recipe. They come from `meta-arm`, maintained by Arm, or from the vendor layer. A TF-A build needs the platform name and the list of images:

```bitbake
# conf/machine/acme-gw8.conf, with meta-arm in bblayers.conf
TFA_PLATFORM = "imx8mp"
TFA_BUILD_TARGET = "bl31"
```

The U-Boot build then finds the file in its sysroot, because the firmware recipes of `meta-arm` install their output in `/firmware/<recipe>`:

```bitbake
# recipes-bsp/u-boot/u-boot_%.bbappend
DEPENDS:append:acme-gw8 = " trusted-firmware-a"
EXTRA_OEMAKE:append:acme-gw8 = " BL31=${RECIPE_SYSROOT}/firmware/trusted-firmware-a/bl31.bin"
```

U-Boot assembles the final image with its own tool, **binman**, from a description in the device tree. If a blob is missing, binman reports it. Do not ignore the message: the resulting file exists but does not boot.

DRAM training firmware usually has a proprietary license. Its recipe must declare the license, install the binary without modification, and, when the vendor requires an explicit acceptance, set `LICENSE_FLAGS`. [Chapter 32](../part-08-security-compliance/32-license-compliance.md) covers this topic.

**Location on the medium.** The ROM reads the first stage from a fixed offset, from a named partition, or from a file. The table of partitions must leave this place free.

![Boot firmware offsets for a GPT disk, i.MX 8M Plus, Rockchip, Allwinner, STM32MP1, and Raspberry Pi 4](../../illustrations/i23.1-boot-media-offsets.svg)

*Figure I23.1. Boot media offsets of common SoC families.*

The offsets differ even inside a family: an SD card for the i.MX 8M Mini needs its image at 33 KiB, and one for the i.MX 8M Plus at 32 KiB. On eMMC, many SoCs boot from a separate hardware boot partition, where the offset may be different again. Check the reference manual of the exact part number.

In a kickstart file, `rawcopy` writes a file without a filesystem, `--offset` sets the position, and `--no-table` keeps it out of the partition table:

```text
part u-boot --source rawcopy --sourceparams="file=u-boot.bin-sd" --ondisk mmcblk0 --no-table --offset 32K
part /boot --source bootimg_partition --ondisk mmcblk0 --fstype=vfat --label boot --active --align 8192 --size 64
part / --source rootfs --ondisk mmcblk0 --fstype=ext4 --label root --align 8192
bootloader --ptable gpt
```

A GPT occupies the first 34 sectors, or 17 KiB, of a disk with 512-byte sectors. An SoC that boots from 8 KiB cannot share the disk with a standard GPT unless its ROM also looks elsewhere.

## 23.4 Boot flow standards: extlinux, boot scripts, and standard boot

Once U-Boot runs, it must find a kernel, a device tree, and a command line. Every method below works. They differ in who owns the logic.

| Method | Description of the boot | Produced by | Fits |
|---|---|---|---|
| Boot script, `boot.scr` | U-Boot commands, compiled with `mkimage` | `UBOOT_ENV` in the U-Boot recipe, or a recipe of its own | Special logic, such as A/B selection |
| extlinux, `extlinux.conf` | Text file with kernel, device tree, and arguments | `UBOOT_EXTLINUX = "1"` | Simple products, several boot entries |
| FIT image with a `bootm` command | Images and configurations in one signed file | A FIT recipe, see [Section 24.5](24-linux-kernel.md) | Verified boot |
| UEFI | EFI application in the system partition | `grub-efi`, `systemd-boot`, or `uki` | Same flow on x86 and Arm |

**Standard boot** is the U-Boot framework that finds these descriptions. It has three concepts: a *bootdev* is a device to search, a *bootmeth* is a method that understands one format, and a *bootflow* is something bootable that was found. It replaces the long `distro_bootcmd` scripts of older boards. At the U-Boot prompt:

```text
=> bootdev list
=> bootflow scan -l
=> bootflow select 0
=> bootflow boot
```

The variable `boot_targets` sets the order of the devices, for example `mmc usb pxe dhcp`.

To generate `extlinux.conf` in the U-Boot recipe:

```bitbake
# conf/machine/acme-gw8.conf
UBOOT_EXTLINUX = "1"
UBOOT_EXTLINUX_ROOT = "root=LABEL=root"
UBOOT_EXTLINUX_CONSOLE = "console=ttymxc1,115200"
UBOOT_EXTLINUX_KERNEL_ARGS = "rootwait ro"
UBOOT_EXTLINUX_FDT = "../acme-gw8.dtb"
```

The recipe writes this file and puts it in the package `u-boot-extlinux`:

```text
# Generic Distro Configuration file generated by OpenEmbedded
LABEL OpenEmbedded
	KERNEL ../Image
	FDT ../acme-gw8.dtb
	APPEND root=LABEL=root rootwait ro console=ttymxc1,115200
```

`UBOOT_EXTLINUX_ROOT` has no default value, and the build stops without it. Note that `root=LABEL=` needs an initramfs, because the kernel alone resolves only device names and partition identifiers such as `PARTUUID=` and `PARTLABEL=`.

For a new product, start with standard boot and extlinux or FIT, and write a script only for logic that these formats cannot express. The fewer lines of U-Boot shell you own, the fewer you must test again at each update.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| No output at all after power-on | Wrong offset, wrong boot switches, or a missing DRAM firmware | Check the medium with `hexdump` at the expected offset, then the boot mode pins |
| SPL prints its banner, then stops | DRAM settings, or BL31 not found in the FIT image | Read the binman messages in `log.do_compile` of U-Boot |
| `Either UBOOT_MACHINE or UBOOT_CONFIG must be set` | The machine does not configure U-Boot | Set one of them in the machine file |
| `*** Warning - bad CRC, using default environment` | No saved environment yet, or a wrong offset | Normal on first boot. If it persists after `saveenv`, compare the offsets |
| `fw_printenv` shows other values than U-Boot | `fw_env.config` does not match the U-Boot configuration | Align the device, offset, and size |
| Only one CPU starts | PSCI is not available | Check the BL31 build and the `psci` node of the device tree |
| The disk image boots, but the partition table is damaged | The bootloader overlaps the GPT | Move the bootloader, or use an MBR table |

## Summary

- The boot chain exists because the ROM can only fill a small SRAM. Each stage prepares the next one.
- TF-A stays resident after boot, so firmware bugs appear as kernel problems.
- `UBOOT_CONFIG` and its flags build several variants of U-Boot for one machine.
- Firmware blobs are recipe outputs like any other, with dependencies and licenses.
- The ROM dictates the location of the first stage. The kickstart file must respect it.
- Standard boot finds extlinux, script, and EFI boot flows without board-specific code.

Practice with [Lab 11](../../labs/lab-11-bsp-layer/README.md).

## Review questions

1. Why does the ROM code not load U-Boot directly on most SoCs?
2. A board boots Linux but shows only one CPU, and `reboot` hangs. Which firmware component do you check first, and why?
3. A machine sets `UBOOT_CONFIG = "sd emmc"`. Which file name do you use in the kickstart file of the SD card image, and what is wrong with `u-boot.bin`?
4. You must change one U-Boot option for all builds of a machine, and another only for the eMMC build. Which mechanism do you use for each?
5. Why can an Allwinner board that boots from 8 KiB not use a standard GPT, and which two solutions exist?
6. When is a boot script still a better choice than `extlinux.conf`?
