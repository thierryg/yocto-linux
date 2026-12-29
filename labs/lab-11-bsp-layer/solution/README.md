# Lab 11. Solution

The complete layer is in [`meta-acme-bsp`](meta-acme-bsp). To use it instead of your own:

```bash
bitbake-layers add-layer ../meta-raspberrypi $LABS/lab-11-bsp-layer/solution/meta-acme-bsp
bitbake-config-build enable-fragment machine/acme-gw4
```

## Answers

**Question 1.** Vendor files use overrides with the name of the reference machine. Your machine has another name, so BitBake ignores the ones that use `raspberrypi4-64`, for example `KBUILD_DEFCONFIG:raspberrypi4-64`. The build works today without it, only because the vendor file adds the general override `raspberrypi4`, which has the same value for this variable. The next vendor update can change that, so add both.

**Question 2.** The operator in the included file decides. A setting that the vendor assigns with `?=` keeps the value that you set before. A setting that the vendor assigns with `=` must be changed after the `require` line.

**Question 3.** The GPU firmware, `start4.elf`, reads `config.txt`, loads the file named by `device_tree`, and modifies it: memory size, serial number, and boot arguments. It gives the address to U-Boot. The boot script of `meta-raspberrypi` passes the same address to the kernel.

**Question 4.** `do_image_wic` copies the file from the deploy directory. Without the dependency, the image task can run before the file exists, or use an old version of it.

**Question 5.** The kernel sets the system clock from the RTC early, before user space can load a module. With both drivers built in, the first log entries and the first certificate checks have the right time.

**Question 6.** The signatures of the recipe change for all machines, so the tool reports that adding the layer changes them. A BSP layer that fails this test forces other teams to rebuild, and can change their products.

## Remarks

- The device tree is loaded by the firmware, not by U-Boot. A signed boot with U-Boot (Chapter 36) needs another design, because the firmware does not check this file.
- `recipes-graphics/cairo/cairo_%.bbappend` removes two options that the vendor layer adds when `vc4graphics` is off. Send such a correction to the vendor layer too, and delete the file when it is accepted.
- `/data` is empty in this image. [Lab 9](../../lab-09-ab-disk-image/README.md) shows how to mount and populate a data partition.
- Without the RTC on the bus, `dmesg` shows an error from the driver, and the boot continues.
