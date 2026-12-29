# Chapter 21. Storage layout with WIC

WIC assembles a complete disk image from the artifacts of a build: partition table, bootloader files, root filesystems, and data partitions. This chapter covers its input language, its plugins, and a layout that supports A/B updates.

## Objectives

After this chapter, you can:

- Write a `.wks` file, and parameterize it with BitBake variables.
- Choose a source plugin for each partition.
- Design an aligned A/B layout for eMMC.
- Flash an image with a block map, and write a source plugin.

## 21.1 Kickstart (`.wks`) syntax and variables in `.wks.in` files

A kickstart file has one `part` line for each partition and one `bootloader` line. It is a description, not a script.

```text
# files/wic/acme-ab.wks.in
bootloader --ptable gpt

part --source bootimg_partition --ondisk ${ACME_DISK} --fstype=vfat --label boot --part-name boot --active --align 4096 --fixed-size ${ACME_BOOT_SIZE}
part / --source rootfs --ondisk ${ACME_DISK} --fstype=ext4 --label rootfs_a --part-name rootfs_a --align 4096 --fixed-size ${ACME_SLOT_SIZE}
part --source rootfs --ondisk ${ACME_DISK} --fstype=ext4 --label rootfs_b --part-name rootfs_b --align 4096 --fixed-size ${ACME_SLOT_SIZE}
part /data --ondisk ${ACME_DISK} --fstype=ext4 --label data --part-name data --use-label --align 4096 --fixed-size ${ACME_DATA_SIZE}
```

| Option | Meaning |
|---|---|
| Mount point (`/`, `/data`) | Optional. WIC adds an `fstab` entry for each mount point other than `/` |
| `--source` | Plugin that supplies the content. Without it, WIC creates an empty filesystem |
| `--ondisk` | Name of the disk on the target, used in the `fstab` entries. The default is `sda` |
| `--fstype`, `--label` | Filesystem and its label |
| `--part-name`, `--part-type` | GPT name and type. Not possible with an MSDOS table |
| `--align` | Start alignment in KiB |
| `--size` | Minimum size. The content can make the partition larger |
| `--fixed-size` | Exact size. The build fails if the content does not fit |
| `--use-label`, `--use-uuid` | How the `fstab` entry identifies the partition |
| `--no-table` | Reserves the space and does not create a table entry, for a raw bootloader |

Sizes are in MiB unless you add a unit. The default partition table is `msdos`, so write `--ptable gpt` explicitly.

A file with the extension `.wks.in` goes through BitBake first: `${ACME_SLOT_SIZE}` is replaced with the value from the image recipe or the machine. An undefined variable becomes empty, without a warning, so give each one a default:

```bitbake
WKS_FILE = "acme-ab.wks.in"
ACME_DISK ?= "mmcblk0"
ACME_BOOT_SIZE ?= "64M"
ACME_SLOT_SIZE ?= "512M"
ACME_DATA_SIZE ?= "128M"
IMAGE_FSTYPES = "wic.zst wic.bmap"
```

The expanded file is copied to the deploy directory next to the image. Read it first when a layout is not what you expect.

## 21.2 Source plugins: `rootfs`, `bootimg_partition`, `bootimg_efi`, and `rawcopy`

A source plugin creates the content of one partition. You need four of them most of the time:

| Plugin | Content | Main input |
|---|---|---|
| `rootfs` | A copy of the root filesystem directory, or another image with `--rootfs-dir` | `IMAGE_ROOTFS`, `--exclude-path` |
| `bootimg_partition` | Files from the deploy directory | `IMAGE_BOOT_FILES` |
| `bootimg_efi` | An EFI system partition with GRUB, systemd-boot, or a UKI | `--sourceparams="loader=systemd-boot"` |
| `rawcopy` | The bytes of one file, without a filesystem | `--sourceparams="file=u-boot.bin"` |

`IMAGE_BOOT_FILES` accepts names, patterns, and a new name after a semicolon:

```bitbake
IMAGE_BOOT_FILES = "Image acme-gateway-revb.dtb;board.dtb boot.scr"
```

This pattern places a bootloader at a fixed offset, before the first partition. The offset comes from the reference manual of the SoC (Chapter 23):

```text
part --source rawcopy --sourceparams="file=imx-boot" --no-table --align 33
```

`rootfs` accepts `--exclude-path`, which is useful to split one image into two partitions:

```text
part /     --source rootfs --fstype=ext4 --exclude-path=opt/
part /opt  --source rootfs --rootfs-dir=${IMAGE_ROOTFS}/opt --fstype=ext4
```

The files that a plugin reads must be deployed before the task runs. BitBake does not read your kickstart file, so declare the dependency in the image:

```bitbake
do_image_wic[depends] += "acme-boot-script:do_deploy"
```

> **Legacy LTS (5.0):** The names use a hyphen: `bootimg-partition`, `bootimg-efi`. WIC in 6.0 converts a hyphen to an underscore, so old files still work. Use the underscore in new files.

## 21.3 `files/wic/` for kickstart files, `scripts/lib/wic/plugins/source/` for plugins, and the split of `wic` from OE-Core

In 6.0, WIC is a separate project with its own repository, and a normal recipe: `wic-native`. OE-Core keeps the `image_types_wic` class, which connects it to the build. The paths in a layer changed with the split:

| Content | Yocto 6.0 | Yocto 5.0 |
|---|---|---|
| Kickstart files of a layer | `<layer>/files/wic/` | `<layer>/wic/` or `<layer>/scripts/lib/wic/canned-wks/` |
| Source plugins of a layer | `<layer>/scripts/lib/wic/plugins/source/` or `<layer>/lib/wic/plugins/source/` | `<layer>/scripts/lib/wic/plugins/source/` |
| The tool itself | Recipe `wic`, own repository | `scripts/wic` in OE-Core |

`WKS_FILE` names one file. The class searches it in the directory of the recipe, and then in `files/wic/` of each entry in `BBPATH`. If it is missing, the build reports `No kickstart files from WKS_FILES were found`.

To change a layout, edit the file and build the image again. The packages do not change, so BitBake mainly repeats the last image tasks. Then inspect the disk:

```bash
# In the build directory
bitbake acme-image
zstd -dkf tmp/deploy/images/qemuarm64/acme-image-qemuarm64.rootfs.wic.zst -o /tmp/acme.wic
fdisk -l -o Device,Start,Size,Name /tmp/acme.wic
```

The `wic` command can also run by hand. `wic ls`, `wic cp`, and `wic rm` list and change the files inside a partition without mounting it. The tool comes from `wic-native`, and the partition tools that it needs come from the sysroot of `wic-tools`:

```bash
# In the build directory, once: two separate commands
bitbake wic-tools
bitbake wic-native -c addto_recipe_sysroot

sysroot=$(bitbake-getvar -r wic-tools --value RECIPE_SYSROOT_NATIVE | tail -n 1)
oe-run-native wic-native wic ls -n $sysroot /tmp/acme.wic
```

These commands help in development. A release image must come from BitBake.

> **Warning:** `wic create` by hand starts BitBake with the Python of the native sysroot. If the build uses the public hash equivalence server, for example with the fragment `core/yocto/sstate-mirror-cdn`, this fails: `No module named 'websockets'`. Let BitBake create the image instead.

## 21.4 A/B partitioning, data partitions, and alignment for eMMC

An A/B layout has two root partitions of the same size. The device runs from one slot and writes an update to the other one. The change of slot is a single write in the bootloader state, so an interrupted update leaves a working system.

![eMMC layout with A/B slots: hardware partitions, then boot, rootfs_a, rootfs_b, and data in the user area.](../../illustrations/i21.1-emmc-ab-layout.svg)

*Figure I21.1. eMMC layout with A/B slots.*

Design rules:

- **Identical slots.** Use `--fixed-size` with the same value. If a slot follows the size of its content, a larger release does not fit in the field, and you cannot repartition thousands of devices safely.
- **Room for growth.** The size of a slot is a decision for the life of the product. Twice the size of the first release is a common starting point.
- **Data at the end.** The last partition can grow to the end of the storage at first boot, because no other partition follows it.
- **Kernel inside the slot.** The kernel and its modules must come from the same build. If the kernel is in a shared boot partition, a root filesystem update cannot replace both together.
- **Nothing writable in a slot.** Use `read-only-rootfs`, and keep state in the data partition (Section 20.8).
- **Stable names.** Refer to partitions by GPT name (`root=PARTLABEL=rootfs_a`) or by a fixed UUID. The number of a device such as `mmcblk0` can change with the kernel version.

**Alignment** matters because flash is erased in large blocks. A partition that begins in the middle of an erase block causes extra writes, and shares that block with its neighbor. Use `--align 4096`, which is 4 MiB, unless the data sheet of the chip requires more.

**eMMC has hardware partitions.** `boot0`, `boot1`, and RPMB are separate areas with their own addresses. WIC describes only the user area. A bootloader in `boot0` is written by the factory tool or by U-Boot. Two boot areas allow a redundant bootloader update.

Do not store a serial number or a calibration value in a partition that the image contains: flashing the image again erases it.

## 21.5 Block maps and fast flashing with `bmaptool`

A disk image is mostly empty. A block map lists the blocks that contain data, with a checksum for each range. `bmaptool` writes only these blocks, and verifies them while it reads:

```bitbake
IMAGE_FSTYPES = "wic.zst wic.bmap"
```

```bash
# In tmp/deploy/images/<machine>/. Check the device name first.
lsblk
sudo bmaptool copy acme-image-qemuarm64.rootfs.wic.zst /dev/sdX
```

`bmaptool` finds the `.bmap` file next to the image. It refuses to write to a mounted device, and it decompresses on the fly.

> **Warning:** Blocks that are not in the map keep their **old** content. This is correct for a filesystem image, because these blocks are unused. It is a problem when old data must disappear, for example a previous U-Boot environment. Erase the device first (`blkdiscard /dev/sdX`), or give that partition real content with the `empty` plugin and its `fill` parameter.

In a factory, also consider the total time per device. A programmer that writes the eMMC before assembly may be faster than USB, and it needs the same files.

## 21.6 Writing a source plugin

Write a plugin when the content of a partition must be computed at image creation, and a recipe that deploys a file for `rawcopy` is not enough. Try the recipe first: it has a cache and dependencies, and a plugin has neither.

```mermaid
classDiagram
    class SourcePlugin {
        +name
        +do_configure_partition()
        +do_stage_partition()
        +do_prepare_partition()
        +do_post_partition()
        +do_install_disk()
    }
    class RootfsPlugin {
        name = rootfs
    }
    class RawCopyPlugin {
        name = rawcopy
    }
    class BootimgPartitionPlugin {
        name = bootimg_partition
    }
    class ImagerPlugin {
        +do_create()
    }
    class DirectPlugin {
        name = direct
    }
    class PartitionedImage
    class Partition {
        +source
        +size
        +source_file
        +prepare()
    }
    class KickStart {
        +partitions
        +bootloader
    }
    SourcePlugin <|-- RootfsPlugin
    SourcePlugin <|-- RawCopyPlugin
    SourcePlugin <|-- BootimgPartitionPlugin
    ImagerPlugin <|-- DirectPlugin
    DirectPlugin --> KickStart : reads
    DirectPlugin --> PartitionedImage : assembles
    KickStart *-- Partition
    Partition ..> SourcePlugin : calls
```

*Figure D21.1. WIC plugin model.*

For each partition, WIC calls `do_configure_partition`, `do_stage_partition`, `do_prepare_partition`, and `do_post_partition` of the plugin that `--source` names. When the disk is complete, it calls `do_install_disk` once. A plugin is a class with a `name`, and most plugins implement one method:

```python
# meta-acme/scripts/lib/wic/plugins/source/acme_header.py
"""Copy a deployed file, preceded by a header with its size and checksum."""

import os
import struct
import zlib

from wic import WicError
from wic.misc import get_bitbake_var
from wic.pluginbase import SourcePlugin


class AcmeHeaderPlugin(SourcePlugin):
    name = "acme_header"

    @classmethod
    def do_prepare_partition(cls, part, source_params, cr, cr_workdir,
                             oe_builddir, bootimg_dir, kernel_dir,
                             rootfs_dir, native_sysroot):
        if "file" not in source_params:
            raise WicError("acme_header: the parameter file= is missing")

        deploy = kernel_dir or get_bitbake_var("DEPLOY_DIR_IMAGE")
        with open(os.path.join(deploy, source_params["file"]), "rb") as f:
            data = f.read()

        # 16 bytes: magic, length, CRC-32
        header = struct.pack("<8sII", b"ACMEBOOT", len(data), zlib.crc32(data))

        dst = os.path.join(cr_workdir, "acme-header.%s" % part.lineno)
        with open(dst, "wb") as f:
            f.write(header + data)

        # Required results: the file, and its size in KiB (an integer)
        part.source_file = dst
        part.size = max(part.size, (os.path.getsize(dst) + 1023) // 1024)
```

```text
part --source acme_header --sourceparams="file=firmware.bin" --part-name firmware --fixed-size 8M --align 4096
```

Rules for a good plugin:

- Raise `WicError` with a clear message. A plugin that ignores a missing file creates a disk that fails in the field.
- Write temporary files in `cr_workdir`, and use `part.lineno` in the name, because two partitions can use the same plugin.
- `get_bitbake_var` sees only the variables listed in `WICVARS`. Add yours in the image: `WICVARS:append = " ACME_KEY_ID"`.
- Do not use the current date or random data, so that the image stays reproducible.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `No kickstart files from WKS_FILES were found` | The file is in `wic/`, the 5.0 location | Move it to `files/wic/` |
| `Actual rootfs size ... is larger than allowed size` | The content does not fit in `--fixed-size` | Reduce the content, or decide on a larger slot before the first shipment |
| `No boot files defined, IMAGE_BOOT_FILES unset` | The variable is empty for this machine | Set it in the machine or in the image |
| A file is missing in the boot partition, but only in a clean build | No dependency on the recipe that deploys it | Add it to `do_image_wic[depends]` |
| A `${VAR}` disappears from the layout | The variable is not defined | Set a default, and read the expanded `.wks` file |
| The device mounts the wrong `/data` | `fstab` contains a device name from the default `sda` | Set `--ondisk`, or use `--use-label` |
| Old settings survive a new flash | `bmaptool` skipped the empty blocks | Run `blkdiscard` first |

## Summary

- A `.wks` file describes the disk. A `.wks.in` file adds BitBake variables.
- `rootfs`, `bootimg_partition`, `bootimg_efi`, and `rawcopy` cover most needs.
- In 6.0, `wic` is a separate project, and kickstart files are in `files/wic/`.
- An A/B layout has two fixed, equal, read-only slots and a data partition at the end, aligned to 4 MiB.
- A block map makes flashing faster, but it does not erase old data.

Practice with [Lab 9](../../labs/lab-09-ab-disk-image/README.md).

## Review questions

1. What is the difference between `--size` and `--fixed-size`, and which one do you use for an A/B slot?
2. Why is the data partition the last one?
3. The kernel is in the boot partition and the modules are in the slots. What can go wrong during an A/B update?
4. You add `imx-boot` to a `.wks` file with `rawcopy`. The build passes on your computer and fails in CI. Why?
5. A device flashed with `bmaptool` still starts with an old U-Boot environment. Explain.
