# Part V: BSP and boot

From the power button to the application

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 23 | Boot chain | Lab 11 |
| 24 | Linux kernel | Lab 10 |
| 25 | Device tree and board bring-up | Lab 11 |
| 26 | Init system and system integration | |

> **Trainer:** Start the kernel build of Lab 10 now, before the first slide. It compiles while you present the first two chapters. Ask which SoC each participant works on, and use these names in the examples.

## Why a chain of loaders

- The ROM code cannot change, and knows few boot devices.
- DRAM does not work after reset.
- The first program must fit in the internal SRAM.
- Each stage prepares the next one, and can verify it.

| Family | First stage | Example |
|---|---|---|
| TF-A | BL2 | STM32MP |
| SPL | U-Boot SPL | i.MX 8M, Rockchip |

## From power-on to user space

{{diagram D23.1}}

## Who runs where

| Stage | Exception level | Stays after boot |
|---|---|---|
| SPL or BL2 | EL3 | No |
| BL31 | EL3 | **Yes**: PSCI |
| OP-TEE | Secure EL1 | Yes |
| U-Boot | EL2 | No |
| Linux | EL2 or EL1 | Yes |

One CPU only, or a blocked reboot: look at BL31 first.

## U-Boot: several builds for one machine

```bitbake
UBOOT_CONFIG ??= "sd emmc"
UBOOT_CONFIG[sd] = "acme_gw8_defconfig"
UBOOT_CONFIG[emmc] = "acme_gw8_defconfig"
UBOOT_CONFIG_FRAGMENTS[emmc] = "acme-emmc-boot.config"
UBOOT_CONFIG_BINARY[sd] = "flash.bin"
```

- `UBOOT_MACHINE` or `UBOOT_CONFIG`, never both
- Fragments with flags: from the U-Boot source tree
- `.cfg` files in `SRC_URI`: from your layer, for all builds

## U-Boot environment

- Product logic: in the default environment, under version control
- Saved environment: state only, such as the active slot
- From Linux: `libubootenv` and `/etc/fw_env.config`
- The offsets must match the U-Boot configuration

> **Trainer:** Ask who can change the environment on their product, and what happens to a signed boot if an attacker can. This prepares Part VIII.

## Where the ROM looks

![Boot media offsets](../illustrations/i23.1-boot-media-offsets.svg)

> **Trainer:** The question to ask is where the first partition may start. The Allwinner line shows the classic trap: 8 KiB is inside the GPT.

## Firmware artifacts

{{diagram D23.2}}

## Four ways to describe a boot

| Method | Fits |
|---|---|
| `boot.scr` | Special logic, such as A/B |
| `extlinux.conf` | Simple products |
| FIT image | Verified boot |
| UEFI | Same flow on x86 and Arm |

Standard boot in U-Boot finds them: `bootflow scan -l`.

## Which kernel recipe?

| Recipe | Fits |
|---|---|
| `linux-yocto` | QEMU, x86, good mainline support |
| Vendor kernel | Bring-up, missing drivers |
| Your own recipe | A product on a stable or LTS branch |

Your recipe can reuse everything: `require recipes-kernel/linux/linux-yocto.inc`.

## Kernel configuration assembly

1. Base: `KBUILD_DEFCONFIG`, a `defconfig` file, or the BSP description
2. Fragments and `.scc` files of `SRC_URI`
3. `KERNEL_FEATURES`
4. `do_kernel_configme` merges: the last definition wins.
5. `make olddefconfig` applies the dependencies, **without an error**.
6. `do_kernel_configcheck` compares request and result.

> **Trainer:** Insist on steps 5 and 6. Kconfig drops an option without an error, and only the audit task compares the request with the result. The next slide shows when even this task stays silent.

## Fragments

```text
# features/watchdog/watchdog.scc
kconf hardware watchdog.cfg
```

```bash
bitbake virtual/kernel -c kernel_configcheck -f
```

- A plain `.cfg` file in `SRC_URI` loses options **without a message**.
- Classified as `hardware`, each lost option gives a warning.
- In CI: `KMETA_AUDIT_WERROR = "1"`
- `savedefconfig` file: set `KCONFIG_MODE = "--alldefconfig"`

## External modules

```bitbake
inherit module
SRC_URI = "file://Makefile file://training_beat.c"
S = "${UNPACKDIR}"
KERNEL_MODULE_AUTOLOAD += "training_beat"
```

- Package: `kernel-module-training-beat`, with hyphens
- Autoload: module name, in the recipe that builds the module
- The first external module compiles the kernel locally

## FIT image content

{{diagram D24.2}}

## FIT images have their own recipe

```bitbake
KERNEL_CLASSES += "kernel-fit-extra-artifacts"
MACHINE_ESSENTIAL_EXTRA_RDEPENDS += "linux-yocto-fitimage"
KERNEL_DEPLOY_DEPEND = "linux-yocto-fitimage:do_deploy"
```

- An initramfs change no longer rebuilds the kernel.
- `fitImage` in `KERNEL_IMAGETYPES` is now an error.
- Read `fit-image.its` first when a boot fails.

## Rust in the kernel

- Off by default: `KERNEL_FEATURES:append:pn-linux-yocto = " rust"`
- Adds Rust, Clang, and bindgen to the build
- `make rustavailable` stops the build if the tools do not match
- External modules: `inherit module-rust`

Enable it when you need a driver that is written in Rust.

## Kernel version: the real cost

| Choice | Cost |
|---|---|
| Vendor | Late fixes, thousands of patches to move |
| Latest stable | A new version every 9 to 10 weeks |
| LTS | Frozen hardware support, end of life |
| `linux-yocto` | Project calendar, limited BSP coverage |

6.18 ends in December 2028, Wrynose in April 2030.

> **Trainer:** Let the group calculate the gap: sixteen months. Then ask who maintains the kernel of their product in the last year of its life.

## Lab 10. Kernel fragment and external module

- A fragment with two mistakes: the audit first finds one, then both.
- Package `training_beat`, and load it at boot.
- Set its interval in the recipe, not in the C file.

**Result:** the module runs in QEMU with an interval of 2 seconds.

## Device tree: kernel tree or own recipe

| | Kernel tree | Own recipe |
|---|---|---|
| Upstream | Natural | Needs conversion |
| Build cycle | Kernel recipe again | Short |
| Several kernels | One patch each | One source |

```bitbake
inherit devicetree
SRC_URI = "file://acme-gw4.dts"
COMPATIBLE_MACHINE = "^acme-gw4$"
```

## Who applies an overlay?

| Applied by | How |
|---|---|
| Build | Kernel makefile |
| U-Boot | `fdt apply`, or `fdtoverlays` in extlinux |
| U-Boot and FIT | `bootm addr#base#overlay` |
| Raspberry Pi firmware | `dtoverlay=` in `config.txt` |

The base needs symbols: `dtc -@`. Test on the host with `fdtoverlay`.

## Bring-up: one unknown at a time

| Stage | Evidence |
|---|---|
| ROM, SPL | Banner on the UART |
| DRAM | Stress test over temperature |
| U-Boot | Storage and network at the prompt |
| Kernel | Console, first with `earlycon` |
| Root filesystem | Login over NFS |
| Peripherals | `devices_deferred` is empty |
| Storage | One hundred cold boots |

> **Trainer:** Ask for the worst bring-up story of the group, and locate it in this table. The cause is nearly always a stage that was declared finished without evidence.

## Fast iteration

| You changed | Shortest loop |
|---|---|
| Device tree | `bitbake -c deploy`, TFTP, reset |
| Kernel | `devtool modify`, TFTP |
| Module or application | `devtool deploy-target` |
| Package list | Extract again in the NFS directory |

With an NFS root, the network manager must leave the interface alone.

## A BSP layer contains differences

```bitbake
MACHINEOVERRIDES =. "raspberrypi4-64:"
require conf/machine/raspberrypi4-64.conf
MACHINE_FEATURES_OPTED_OUT:remove = "rtc"
PREFERRED_PROVIDER_virtual/dtb = "acme-devicetree"
```

- Every append line uses the override of your machine.
- No distro policy, no copy of vendor recipes
- Proof: `yocto-check-layer`

## Lab 11. BSP layer for a board

- ACME GW4: a Raspberry Pi 4 with an RTC, a LED, a button, and no radio
- Machine, device tree, two fragments, disk layout
- The build steps need no board.

**Result:** a bootable SD card image, and a layer that changes no other machine.

## Selecting the init system

| `INIT_MANAGER` | Fits |
|---|---|
| `systemd` | Most products |
| `sysvinit` | Existing init scripts |
| `mdev-busybox` | Very small images |

- Default in 6.0: `systemd`. Poky: `sysvinit`
- `none` no longer exists.
- State the choice in your distro.

## A service in a recipe

```bitbake
inherit systemd useradd
SYSTEMD_SERVICE:${PN} = "acme-agent.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"
USERADD_PACKAGES = "${PN}"
USERADD_PARAM:${PN} = "--system --user-group acme"
```

- Enabled twice: in the image, and as a preset on the target
- Sockets: name the socket, the class finds the service.

## Three levels of supervision

| Level | Detects |
|---|---|
| `WatchdogSec=` | A blocked process |
| `StartLimitBurst=` | Repeated failures |
| `WATCHDOG_RUNTIME_SEC` | A blocked kernel or systemd |

> **Trainer:** A watchdog that is fed from a separate thread proves only that the thread runs. Ask what a useful self-check looks like for each product.

## Startup with both watchdogs

{{diagram D26.1}}

## Devices, network, time

- udev rules give stable names: `/dev/modem-at`
- One network manager for each interface
- `network-online.target` waits: avoid it if a cable can be absent.
- No valid clock, no TLS: `time-sync.target` and your own NTP servers

## Static IDs

```bitbake
USERADDEXTENSION = "useradd-staticids"
USERADD_UID_TABLES = "files/acme-passwd"
USERADD_GID_TABLES = "files/acme-group"
USERADD_ERROR_DYNAMIC = "error"
```

Dynamic numbers depend on the installation order. After an update, files on the data partition belong to another service.

> **Trainer:** This costs one hour before the first release, and a field migration after it. Recommend it to every group.

## Generic image, unique device

- Identity: secure element or factory partition
- Configuration and state: data partition
- First-boot work must be safe to run twice.
- `ConditionFirstBoot=` is never true with the default empty `machine-id`.
- Private keys: generated on the device

## Recap

- Each boot stage prepares the next one. BL31 stays.
- Ask for options with fragments, and prove them with the audit.
- Modules and FIT images are recipes of their own.
- Bring-up is a series of stages with evidence.
- A BSP layer contains only differences.
- Static IDs and supervision belong in the first release.
