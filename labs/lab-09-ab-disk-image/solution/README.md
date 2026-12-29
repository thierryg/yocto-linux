# Solution of Lab 9

Copy the files over your layer. The folder contains only the files that this lab adds or changes:

```bash
cp -r $LABS/lab-09-ab-disk-image/solution/meta-acme/. $ACME/
```

| File | Purpose |
|---|---|
| `files/wic/acme-ab.wks.in` | The layout |
| `recipes-core/images/acme-image-disk.inc` | Formats, sizes, kernel, read-only root, QEMU settings |
| `recipes-core/images/acme-image.bb` | The image of Lab 8, with one `require` line more |
| `recipes-bsp/acme-boot-script/` | The U-Boot script and its recipe |

## Answers

**Question 1.** The U-Boot variable `slot`, with the value `a` or `b`. The kernel receives `root=PARTLABEL=rootfs_a`, the GPT name of the partition. A device name such as `/dev/vda2` depends on the driver and on the order of detection. The GPT name does not.

**Question 2.** WIC adds an entry to `/etc/fstab` for each partition with a mount point other than `/`. Two partitions cannot have the same mount point in one file, so slot B has none. The kernel mounts the root filesystem, and the same `fstab` is correct in both slots.

**Question 3.** The kernel and the modules must come from the same build. If the kernel is in the slot, an update replaces both, and a rollback restores both.

**Question 4.** The mapped blocks correspond to the filesystem content of the two slots and a little metadata. `bmaptool` writes this part only. In our test build the map contains 249 MiB, which is 20% of a disk of 1.2 GiB.

**Question 5.** The script does not store the choice. A real update system needs a persistent slot state, a counter of failed starts, and a confirmation from the running system. Chapter 37 and Lab 17 add them.

## Notes

- `QB_*` variables change only the behavior of `runqemu`. They have no effect on the disk.
- Without `QB_DRIVE_TYPE`, `runqemu` attaches a `wic` disk as SCSI. The script looks for a virtio disk, so U-Boot would stop at its prompt.
- `ACME_DISK` is `vda` for QEMU. For a board with eMMC, set `ACME_DISK = "mmcblk0"` in the machine configuration.
- `COMPATIBLE_MACHINE` limits the script to `qemuarm64`, because the script uses its console name. Another board needs its own `boot.cmd`.
- With a read-only root, `/var/lib` becomes writable during the boot, when `var-volatile-lib.service` finishes. `systemd-networkd-persistent-storage.service` writes there but is not ordered after it, so it fails on some starts. The capstone project corrects this with a drop-in file that contains `After=var-volatile-lib.service`. See `acme_gateway_order_networkd` in the [image recipe of Lab 19](../../lab-19-capstone/solution/meta-acme-gateway/recipes-core/images/acme-gateway-image.bb).
