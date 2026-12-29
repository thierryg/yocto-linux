# Lab 9. Build an A/B disk image

You turn the image of Lab 8 into a complete disk with two root filesystem slots, a boot partition, and a data partition. Then you check the partition table and start both slots in QEMU, through U-Boot.

| | |
|---|---|
| **Chapter** | [Chapter 20](../../book/part-04-layers-distro-machine-image/20-images-rootfs.md) and [Chapter 21](../../book/part-04-layers-distro-machine-image/21-wic-storage-layout.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 8](../lab-08-layer-distro/README.md): the layer `meta-acme`, or a copy of its solution |
| **Result** | Partition table matches the specification |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course, and `$ACME` is the path to `meta-acme`. The layer and the distro `acme` must be enabled:

```bash
export LABS=/path/to/labs
export ACME=/path/to/meta-acme
bitbake-layers add-layer $ACME
bitbake-config-build enable-fragment distro/acme
```

## Specification

| Partition | Name and label | Filesystem | Size | Content |
|---|---|---|---|---|
| 1 | `boot` | vfat | 64 MiB | The U-Boot script `boot.scr` |
| 2 | `rootfs_a` | ext4 | 512 MiB | Root filesystem and kernel |
| 3 | `rootfs_b` | ext4 | 512 MiB | The same content |
| 4 | `data` | ext4 | 128 MiB | Empty, mounted on `/data` |

The partition table is GPT. Each partition starts on a 4 MiB boundary. The root filesystem is read-only.

## Step 1. Install the boot script

U-Boot looks for `boot.scr` in the partition that has the bootable flag. The script selects a slot, loads the kernel from it, and starts it. Copy the recipe of the script into your layer, and read `boot.cmd`:

```bash
cp -r $LABS/lab-09-ab-disk-image/starter/recipes-bsp $ACME/
cat $ACME/recipes-bsp/acme-boot-script/files/boot.cmd
```

**Question 1.** Which variable selects the slot? What does the script use to tell the kernel where its root filesystem is, and why not `/dev/vda2`?

## Step 2. Write the layout

Create `$ACME/files/wic/acme-ab.wks.in` from the specification. Use BitBake variables for the disk name and for the sizes: `ACME_DISK`, `ACME_BOOT_SIZE`, `ACME_SLOT_SIZE`, and `ACME_DATA_SIZE`.

**Question 2.** Only one of the two slots has the mount point `/` in the solution. What does WIC do with the mount point of a partition?

## Step 3. Change the image

Create `$ACME/recipes-core/images/acme-image-disk.inc`, and require it at the end of `acme-image.bb`. The file must:

1. Generate `wic.zst` and `wic.bmap`, with your `.wks.in` file and a default for each variable.
2. Put `boot.scr` in the boot partition, and declare the dependency on the recipe that deploys it.
3. Install the package `kernel-image` in the root filesystem.
4. Enable `read-only-rootfs`, and create the directory `/data`.

Set `WKS_FILE_DEPENDS_BOOTLOADERS = ""`. This image has no EFI bootloader, so there is no reason to build one.

Add this block so that `runqemu` starts the disk through U-Boot, as a real board does:

```bitbake
EXTRA_IMAGEDEPENDS:append:qemuarm64 = " u-boot:do_deploy"
QB_DEFAULT_FSTYPE:qemuarm64 = "wic.zst"
QB_DEFAULT_BIOS:qemuarm64 = "u-boot.bin"
QB_DEFAULT_KERNEL:qemuarm64 = "none"
QB_FSINFO:qemuarm64 = "wic:no-kernel-in-fs"
QB_DRIVE_TYPE:qemuarm64 = "/dev/vd"
QB_MEM:qemuarm64 = "-m 512"
```

**Question 3.** Why does the kernel go into the slots, and not into the boot partition?

## Step 4. Build and inspect

```bash
bitbake acme-image
ls -lh tmp/deploy/images/qemuarm64/ | grep acme-image
```

Read the expanded layout, which is next to the image with the extension `.wks`. Then list the partitions:

```bash
zstd -dkf tmp/deploy/images/qemuarm64/acme-image-qemuarm64.rootfs.wic.zst -o /tmp/acme.wic
fdisk -l -o Device,Start,Size,Name /tmp/acme.wic
```

**Question 4.** Compare the size of `/tmp/acme.wic` with the number of mapped blocks in the `.wic.bmap` file. How much data does `bmaptool` write?

## Step 5. Start both slots

`acme-image` is the production image, so you cannot log in. Build the development image, which uses the same layout:

```bash
bitbake acme-image-dev
runqemu acme-image-dev wic.zst nographic slirp snapshot
```

`runqemu` decompresses the disk to a temporary copy, and the `snapshot` option discards the changes at the end. It is required for a `.zst` file. Before U-Boot reads `boot.scr`, it prints a few errors about EFI: it tries EFI first, and this disk has none.

On the target:

```bash
cat /proc/cmdline
mount | grep -E ' (/|/data) '
touch /test
```

The last command must fail. Leave QEMU with `Ctrl-a x` and start it again. This time, press a key to interrupt U-Boot, and select the other slot:

```text
=> setenv slot b
=> boot
```

> **Note:** On some starts, the console shows `FAILED` for "Enable Persistent Storage in systemd-networkd". This is a race in the start order. It does not prevent the boot, and the notes of the solution give the correction.

**Question 5.** The selection of slot B is lost at the next start. What is missing for a real update system?

## Check your work

```bash
$LABS/lab-09-ab-disk-image/verify.sh
```

## Clean up

Keep `$ACME`: the capstone project uses this layout.

```bash
rm -f /tmp/acme.wic
```
