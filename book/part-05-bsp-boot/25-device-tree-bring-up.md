# Chapter 25. Device tree and board bring-up

The device tree tells the firmware and the kernel what is on the board. This chapter shows how to build device trees in OpenEmbedded, where overlays are applied, and how to bring up a new board in short, verifiable steps.

## Objectives

After this chapter, you can:

- Build a device tree in the kernel tree or in a recipe of its own.
- Say which program applies an overlay on your board, and what it needs.
- Plan a bring-up as a series of stages with a pass criterion for each one.
- Replace the kernel, the device tree, and the root filesystem without writing to flash.
- Create a BSP layer for a board derived from a reference design.

## 25.1 `KERNEL_DEVICETREE`, external device trees, and `devicetree.bbclass`

A device tree source can live in two places.

**In the kernel tree.** The machine lists the files, with their path below `arch/<arch>/boot/dts/`:

```bitbake
# conf/machine/acme-gw8.conf
KERNEL_DEVICETREE = "freescale/acme-gw8.dtb freescale/acme-gw8-lite.dtb"
```

Your source file enters the tree with a patch, which also adds it to the makefile of its directory. This is the right place if you plan to send the board upstream, or if you maintain a kernel branch anyway. The compiled files are deployed in `tmp/deploy/images/<machine>/` without the vendor directory, and packaged in `kernel-devicetree`. Set `KERNEL_DTBVENDORED = "1"` to keep the directory in `/boot`.

**In a recipe of its own.** The class `devicetree` compiles the sources of your layer against the include files of the selected kernel:

```bitbake
# recipes-bsp/acme-devicetree/acme-devicetree.bb
SUMMARY = "Device trees of the ACME boards"

inherit devicetree

SRC_URI = "file://acme-gw4.dts"

COMPATIBLE_MACHINE = "^acme-gw4$"
```

```bitbake
# conf/machine/acme-gw4.conf
PREFERRED_PROVIDER_virtual/dtb = "acme-devicetree"
```

The class has these properties:

- It compiles every `.dts` file in the source directory, or only those named in `DT_FILES`.
- It depends on `virtual/kernel:do_configure`, not on the compilation of the kernel. The kernel source must be present, but nothing needs a compiled kernel until the end of the build.
- `bitbake -c deploy acme-devicetree` is therefore a short command after a change. The default task `build` also completes the kernel recipe, so do not use it in this loop.
- It deploys to a subdirectory, `tmp/deploy/images/<machine>/devicetree/`, so there is no conflict with files of the kernel recipe.
- It keeps symbols (`dtc -@`), which overlays need.
- `COMPATIBLE_MACHINE` matches nothing by default. You must set it.

When `PREFERRED_PROVIDER_virtual/dtb` is set, `kernel-fit-image` also takes the device trees from this recipe. If the same file name exists in both places, the external one wins.

| Question | Kernel tree | Own recipe |
|---|---|---|
| Upstream submission | Natural | Needs a conversion to a patch |
| Kernel upgrade | Patch may conflict | Include files may have changed |
| Edit and build cycle | Long: the kernel recipe runs again | Short |
| Several kernels for one board | One patch per kernel | One source |

Keep the device tree a description of the hardware. Software policy, such as a boot argument or an update slot, belongs in the bootloader configuration.

## 25.2 Overlays, and who applies them

An overlay (`.dtbo`) is a fragment that modifies a base device tree. It fits hardware that varies: an expansion board, a display option, or a carrier board for a module. The mainline kernel has no interface that lets user space load an overlay at run time. Something must therefore apply it **before** the kernel starts, or at build time.

| Applied by | How | Fits |
|---|---|---|
| Build | The kernel makefile combines a base and overlays (`acme-full-dtbs := acme.dtb option.dtbo`) | A fixed list of variants |
| U-Boot commands | `fdt addr`, `fdt resize`, then `fdt apply` | Detection in a script, for example from an ID EEPROM |
| U-Boot with extlinux | The key `fdtoverlays`, from `UBOOT_EXTLINUX_FDTOVERLAYS` | Static choice per boot entry |
| U-Boot with FIT | `bootm <addr>#conf-base#conf-overlay` | Signed images with options |
| Raspberry Pi firmware | `dtoverlay=` lines in `config.txt` | Raspberry Pi and derived boards |

Three conditions apply in all cases:

- The base must be compiled with symbols. For a device tree of the kernel tree, set `KERNEL_DTC_FLAGS = "-@"`.
- The base needs free space for the additions. This is the purpose of `fdt resize` in U-Boot and of `DT_PADDING_SIZE` in the class.
- U-Boot must be built with `CONFIG_OF_LIBFDT_OVERLAY`.

A short overlay:

```dts
/dts-v1/;
/plugin/;

&i2c1 {
	#address-cells = <1>;
	#size-cells = <0>;

	temperature-sensor@48 {
		compatible = "ti,tmp102";
		reg = <0x48>;
	};
};
```

The class `devicetree` recognizes the `/plugin/;` line and creates a `.dtbo` file. To test the combination on the build host, before any boot:

```bash
fdtoverlay -i acme-gw4.dtb -o test.dtb tmp102.dtbo
dtc -I dtb -O dts test.dtb | grep -A3 temperature-sensor
```

> **Note:** On the target, `/proc/device-tree` shows the tree that the kernel received, after all changes by firmware and bootloader. When a device does not probe, look there first, and not in your source file.

## 25.3 Bring-up checklist, from UART to network boot

Bring-up fails when several unknowns are tested together. Add one element at a time, and do not go on before the current one is reliable.

```mermaid
stateDiagram-v2
    direction TB
    [*] --> Power
    Power --> ROM: Rails, clocks, reset measured
    ROM --> SPL: First stage prints a banner
    SPL --> DRAM: Memory test passes
    DRAM --> UBoot: U-Boot prompt
    UBoot --> Net: ping and tftp work
    Net --> Kernel: Kernel boots over TFTP
    Kernel --> Rootfs: Login on an NFS root
    Rootfs --> Peripherals: Every device probed and tested
    Peripherals --> Storage: Boots from eMMC, cold and warm
    Storage --> [*]
    SPL --> ROM: Hang, wrong offset or DRAM settings
    Kernel --> UBoot: No console, check bootargs
```

*Figure D25.1. Board bring-up stages and the evidence that ends each one.*

| Stage | Check | Typical trap |
|---|---|---|
| Before the board arrives | Boot the image on the reference board, with your layer | Two unknowns at once: new board and new build |
| Power | Rails, sequence, crystal, reset, boot mode pins | Boot pins shared with another function |
| UART | Voltage level, RX and TX, baud rate | 1.8 V UART with a 3.3 V adapter |
| ROM and first stage | Banner, or USB recovery mode of the SoC | Image at a wrong offset |
| DRAM | Vendor stress test, over the temperature range | Settings copied from the reference board with another memory part |
| U-Boot | Storage and Ethernet from the prompt | PHY address or RGMII delays |
| Kernel | `earlycon`, then the normal console | `console=` names another UART |
| Root filesystem | Login over NFS | Kernel without `CONFIG_ROOT_NFS` |
| Peripherals | `/sys/kernel/debug/devices_deferred` is empty | A missing regulator or clock |
| Storage | One hundred cold boots without an error | Fast eMMC mode at the limit of the layout |

If the kernel prints nothing after `Starting kernel ...`, add `earlycon` to the command line. On arm64, the kernel finds the UART through `stdout-path` in the device tree. The output starts before the real console driver is ready, and shows most early crashes.

For drivers that wait for a resource:

```bash
# On the target
cat /sys/kernel/debug/devices_deferred
dmesg | grep -iE 'error|fail|timeout'
```

Record the result of each stage with the board serial number and the build revision. The list becomes the first version of the production test.

## 25.4 Fast iteration over TFTP and NFS

A full image and an SD card take minutes for each test. During bring-up, load the kernel and the device tree over TFTP, and mount the root filesystem over NFS. Nothing is written to flash.

On the build host, share the deploy directory and one extracted root filesystem:

```bash
# In the build directory
bitbake core-image-minimal
sudo mkdir -p /srv/nfs/gw8
sudo tar --numeric-owner -xpf \
  tmp/deploy/images/acme-gw8/core-image-minimal-acme-gw8.rootfs.tar.zst -C /srv/nfs/gw8
echo '/srv/nfs/gw8 192.168.10.0/24(rw,no_root_squash,no_subtree_check)' | sudo tee -a /etc/exports
sudo exportfs -ra
```

> **Warning:** `no_root_squash` gives root on the board full access to this directory. Use a separate network for the lab, never the office LAN.

At the U-Boot prompt:

```text
=> setenv serverip 192.168.10.1
=> setenv ipaddr 192.168.10.20
=> setenv bootargs console=ttymxc1,115200 root=/dev/nfs nfsroot=192.168.10.1:/srv/nfs/gw8,v3,tcp ip=192.168.10.20:::::eth0:off rw
=> tftpboot ${kernel_addr_r} Image
=> tftpboot ${fdt_addr_r} acme-gw8.dtb
=> booti ${kernel_addr_r} - ${fdt_addr_r}
```

The kernel needs a fragment for this. Keep it in the development configuration only:

```text
CONFIG_IP_PNP=y
CONFIG_IP_PNP_DHCP=y
CONFIG_NFS_FS=y
CONFIG_ROOT_NFS=y
```

The Ethernet driver and its PHY driver must be built in, not modules.

On a systemd image, a network manager that reconfigures the interface cuts the board from its own root filesystem. The default file of `systemd-conf`, `80-wired.network`, does not match when the command line contains `nfsroot` or `ip`. If you replace this file, keep both conditions.

| You changed | Shortest loop |
|---|---|
| Device tree | `bitbake -c deploy acme-devicetree`, copy to the TFTP directory, reset |
| Kernel | `devtool modify virtual/kernel`, build, TFTP |
| External module | `devtool deploy-target`, then `modprobe -r` and `modprobe` |
| Application | `devtool deploy-target` |
| Package list | Extract the new archive in the NFS directory |

Go back to the real storage before you call anything finished. Boot over the network hides problems with alignment, power loss, and read-only filesystems.

## 25.5 Creating a BSP layer for a custom board

Most custom boards derive from a reference board. The goal is to express only the **differences**, so that an update of the vendor layer still reaches you.

```text
meta-acme-bsp/
├── conf/
│   ├── layer.conf
│   └── machine/acme-gw4.conf
├── files/wic/acme-gw4.wks
├── recipes-bsp/
│   ├── acme-devicetree/
│   │   ├── acme-devicetree.bb
│   │   └── files/acme-gw4.dts
│   └── u-boot/
│       ├── u-boot_%.bbappend
│       └── files/acme-gw4.cfg
├── recipes-kernel/linux/
│   ├── linux-raspberrypi_%.bbappend
│   └── files/acme-gw4-rtc.cfg
├── COPYING.MIT
├── README.md
└── SECURITY.md
```

The machine file includes the reference machine and corrects it:

```bitbake
# conf/machine/acme-gw4.conf, simplified from Lab 11
MACHINEOVERRIDES =. "raspberrypi4-64:"
require conf/machine/raspberrypi4-64.conf

MACHINE_FEATURES_OPTED_OUT:append = " vc4graphics bluetooth wifi"
MACHINE_FEATURES_OPTED_OUT:remove = "rtc"

PREFERRED_PROVIDER_virtual/dtb = "acme-devicetree"
```

The first line deserves attention. Vendor recipes contain settings such as `KBUILD_DEFCONFIG:raspberrypi4-64`. Your machine has another name, so these overrides would not apply. Adding the reference name to `MACHINEOVERRIDES`, before your own machine, activates them, and your machine stays the most specific override. The vendor file already adds the general name `raspberrypi4`, but not its own name, because BitBake adds `MACHINE` automatically. If the vendor file is a set of `.inc` files made for reuse, include those instead of the machine file.

The device tree uses the same method. It includes the reference file, then changes nodes by label:

```dts
#include "broadcom/bcm2711-rpi-4-b.dts"

/ {
	compatible = "acme,gw4", "raspberrypi,4-model-b", "brcm,bcm2711";
	model = "ACME GW4 gateway";
};

&i2c1 {
	status = "okay";

	rtc@51 {
		compatible = "nxp,pcf85063a";
		reg = <0x51>;
	};
};
```

Keep the `compatible` strings of the reference board after your own. Drivers and firmware that test for the reference board then still work.

Rules for a BSP layer that stays maintainable:

1. **No effect on other machines.** Every assignment in an append file uses the override of your machine. The test is `yocto-check-layer`, which compares signatures with and without the layer.
2. **No policy.** A BSP layer does not set `DISTRO`, `INIT_MANAGER`, or image content. [Chapter 17](../part-04-layers-distro-machine-image/17-layer-design.md) explains why.
3. **No copy of vendor recipes.** Use an append file, or a new recipe that requires the vendor file. A copy misses security fixes.
4. **A README that a new colleague can use:** dependencies with branches, how to flash, where the console is, and who maintains the layer. `yocto-check-layer` also requires patch instructions, an email address, and a `SECURITY.md` file that says how to report a vulnerability.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Starting kernel ...`, then silence | Wrong device tree, or console on another UART | Add `earlycon`, check `stdout-path` and `console=` |
| The kernel shows the model of the reference board | The bootloader or firmware loads another device tree | Check the file name in the boot configuration, then `/proc/device-tree/model` |
| `Nothing PROVIDES 'virtual/dtb'` or an incompatible machine | `COMPATIBLE_MACHINE` not set in the device tree recipe | Set it to your machine |
| `failed on fdt_overlay_apply(): FDT_ERR_NOTFOUND` in U-Boot | Base without symbols, or an unknown label | Build with `-@`, and test with `fdtoverlay` |
| A device never probes, with no error | `status = "disabled"`, or the module is not in the image | Read `/proc/device-tree`, then `devices_deferred` |
| The boot stops when systemd starts, with an NFS root | The network manager resets the interface | Exclude the interface when `nfsroot` is on the command line |
| A vendor setting is missing in your machine | The override of the reference machine is not active | Compare `MACHINEOVERRIDES` with `bitbake-getvar` |

## Summary

- Device trees come from the kernel tree or from a recipe that inherits `devicetree`. The second way gives a much shorter cycle.
- Overlays are applied before the kernel starts, by the build, the bootloader, or the firmware.
- Bring-up is a series of stages. Each one ends with evidence, not with an impression.
- TFTP and NFS remove flash from the test cycle.
- A custom BSP layer contains only differences from the reference board, and touches no other machine.

Practice with [Lab 11](../../labs/lab-11-bsp-layer/README.md).

## Review questions

1. Your team changes the device tree ten times a day. Why is a recipe with the class `devicetree` faster than a patch in the kernel recipe?
2. Who can apply an overlay on a board that boots a signed FIT image, and how is it selected?
3. A board stops after `Starting kernel ...`. Give the first two checks, in order.
4. Why must `MACHINEOVERRIDES` of a derived machine contain the name of the reference machine, and in which order?
5. Your append file for `u-boot` contains `SRC_URI += "file://acme.cfg"`. What is wrong with it in a BSP layer, and which tool reports it?
