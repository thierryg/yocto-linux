# Lab 11. BSP layer for a board

You write the BSP layer of the ACME GW4, a fictional gateway derived from the Raspberry Pi 4 Model B. The layer contains only the differences: a machine, a device tree, two configuration fragments, and a disk layout.

| | |
|---|---|
| **Chapter** | [Chapter 23](../../book/part-05-bsp-boot/23-boot-chain.md), [Chapter 25](../../book/part-05-bsp-boot/25-device-tree-bring-up.md) |
| **Machine** | `acme-gw4`, which you create |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md). For Step 6: a Raspberry Pi 4, an SD card, and a 3.3 V USB serial adapter |
| **Result** | Bootable SD card image for the board |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

The hardware team gives you this list:

| Difference from the Raspberry Pi 4 | Connection |
|---|---|
| Real-time clock NXP PCF85063A, with a battery | I2C 1, address 0x51 |
| Green status LED | GPIO 17, active high |
| Factory reset button | GPIO 27, active low |
| No Wi-Fi, no Bluetooth, no display | |

Without the board, Steps 1 to 5 still work. On a plain Raspberry Pi 4, everything runs except the RTC, which does not answer on the bus.

## Step 1. Prepare the layers

Clone the vendor layer next to the other layers, on the branch of your release:

```bash
export LABS=/path/to/labs
git clone -b wrynose https://git.yoctoproject.org/meta-raspberrypi ../meta-raspberrypi
bitbake-layers add-layer ../meta-raspberrypi
bitbake-layers create-layer ../meta-acme-bsp
rm -r ../meta-acme-bsp/recipes-example
```

Edit `conf/layer.conf` of the new layer: it depends on `core` and `raspberrypi`. Then add it with `bitbake-layers add-layer`.

## Step 2. Write the machine

Create `conf/machine/acme-gw4.conf`. Requirements:

1. It includes `conf/machine/raspberrypi4-64.conf`, and the overrides of that machine are active.
2. The boot goes through U-Boot (`RPI_USE_U_BOOT`), and the UART console is on (`ENABLE_UART`).
3. The machine features contain `rtc`, but not `wifi`, `bluetooth`, or `vc4graphics`.
4. The image types are `wic.zst`, `wic.bmap`, and `ext4`.

Select the machine, then check:

```bash
bitbake-config-build enable-fragment machine/acme-gw4
bitbake-getvar MACHINEOVERRIDES
bitbake-getvar --value MACHINE_FEATURES
```

The command replaces `machine/qemuarm64`, the fragment that Lab 1 enabled. Do not set `MACHINE` in `conf/local.conf` as well: BitBake stops when a fragment and an assignment give the same variable. If your build directory has no machine fragment and sets `MACHINE` in `conf/local.conf`, change that line instead.

**Question 1.** Why is it not enough to include the machine file of the Raspberry Pi 4? Search `meta-raspberrypi` for a setting that uses the override `raspberrypi4-64`.

**Question 2.** Some settings must come before the `require` line and others after it. What decides?

## Step 3. Write the device tree

Copy `$LABS/lab-11-bsp-layer/starter/acme-gw4.dts` to `recipes-bsp/acme-devicetree/files/` in your layer. Complete the part marked `TODO`, then write the recipe `acme-devicetree.bb` with the class `devicetree`.

```bash
bitbake -c deploy acme-devicetree
dtc -I dtb -O dts tmp/deploy/images/acme-gw4/devicetree/acme-gw4.dtb | grep -A3 'rtc@51'
```

In the machine file, select the recipe for `virtual/dtb`, copy the file to the boot partition with `IMAGE_BOOT_FILES`, and tell the firmware to load it with this line of `config.txt`:

```text
device_tree=acme-gw4.dtb
```

`RPI_EXTRA_CONFIG` adds lines to `config.txt`.

**Question 3.** Which program loads the device tree on this board, and which program passes it to the kernel?

**Question 4.** Why must the image task depend on `virtual/dtb:do_deploy`?

## Step 4. Configure the kernel and U-Boot

Write two append files, each with one fragment:

- `linux-raspberrypi`: the I2C controller (`CONFIG_I2C_BCM2835`) and the RTC driver (`CONFIG_RTC_DRV_PCF85063`) are built in.
- `u-boot`: a boot delay of 1 second and the prompt `gw4> `.

Neither file may change another machine.

**Question 5.** The vendor configuration already enables both kernel drivers as modules. What do you gain when they are built in?

## Step 5. Define the disk and build

Write `files/wic/acme-gw4.wks` with an MBR table and three partitions: a boot partition of 128 MB, the root filesystem, and an ext4 partition of 256 MB for `/data`. Set `WKS_FILE` in the machine file.

```bash
$LABS/lab-11-bsp-layer/verify.sh --config
bitbake -n core-image-minimal
bitbake core-image-minimal
```

The dry run shows how much comes from shared state. The kernel, U-Boot, and the firmware of this machine are built or downloaded locally. Plan for about an hour on a normal workstation.

> **Note:** With the revision of `meta-raspberrypi` that we tested (`e1c517a`), `cairo` fails with `invalid PACKAGECONFIG(s): egl`. The vendor layer adds this option when the machine does not have `vc4graphics`, but `cairo` 1.18 no longer has it. Correct it in your layer, for your machine only. This is a normal part of BSP work: vendors test their reference configuration, not yours.

Check that the layer has no effect on other machines:

```bash
yocto-check-layer ../meta-acme-bsp --dependency ../meta-raspberrypi --no-auto-dependency
```

The last option limits the test to your layer. Without it, the tool also tests `meta-raspberrypi`. Plan for about 20 minutes, because it calculates all signatures twice. The tool also asks for a `README` with a maintainer, an email address, and patch instructions, and for a `SECURITY.md` file.

**Question 6.** What would this tool report if an append file used `SRC_URI += ` without an override?

## Step 6. Boot the board

> **Warning:** `bmaptool` overwrites the device that you name. Check the name with `lsblk` before and after you insert the card.

```bash
cd tmp/deploy/images/acme-gw4
sudo bmaptool copy core-image-minimal-acme-gw4.rootfs.wic.zst /dev/sdX
```

Connect the adapter to pins 6 (GND), 8 (TX), and 10 (RX), open the port at 115200 baud, and power the board. Stop at the U-Boot prompt, then continue with `boot`.

```bash
# On the target
cat /proc/device-tree/model; echo
tr '\0' '\n' < /proc/device-tree/compatible
ls /sys/class/leds
dmesg | grep -i rtc
```

Record the result of each stage in a table such as Figure D25.1: firmware, U-Boot, kernel, root filesystem, peripherals.

## Check your work

After the build:

```bash
$LABS/lab-11-bsp-layer/verify.sh
```

## Clean up

```bash
bitbake-config-build enable-fragment machine/qemuarm64
bitbake-layers remove-layer meta-acme-bsp
bitbake-layers remove-layer meta-raspberrypi
```
