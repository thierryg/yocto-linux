# Lab 16. Solution

## Answers

**Question 1.** The private key is an unprotected file in the build directory, and everybody who can read the directory can sign. The same person creates, stores, and uses it, without any record. Production keys belong in an HSM, and only the release job uses them.

**Question 2.** `INITRAMFS_IMAGE = "dm-verity-image-initramfs"`. The recipe copies the root hash into the initramfs, and the FIT configuration that covers the initramfs is signed. With a text file on the boot partition, an attacker changes the root file system, calculates a new hash tree, and replaces the hash in the file. `dm-verity` would only detect flash errors.

**Question 3.** The configuration signature covers the hashes of the kernel and of the initramfs, and the choice of these two together. With only a signature for each image, an attacker can combine an old signed kernel that has a known hole with the current initramfs.

**Question 4.** U-Boot does not refuse it. Without a key in its control device tree, U-Boot checks the hashes but requires no signature, so the image starts. The lesson: a successful boot proves nothing. Test that a wrong image is **refused**, on the final hardware.

**Question 5.** The device is a device mapper node created by `veritysetup` in the initramfs. The script of the initramfs reads the root hash from `/usr/share/misc/dm-verity.env`, a file that the build copied there. The boot command matters too: `bootm <fit> - <fdt>` starts the signed kernel **without** the initramfs. With a `root=` value that the kernel can resolve, such as `PARTLABEL=rootfs`, the system then runs normally on the unprotected partition. The first version of this lab had this mistake, and only the test with a modified file showed it.

**Question 6.** The signature of the configuration is correct, because its list of hashes did not change. Then the hash of the kernel does not match the data, and U-Boot reports a bad data hash. `bootm` stops, and the boot command prints `LAB16: boot refused`.

**Question 7.** No. `dm-verity` checks a block when it is read. The block with the changed byte is in `libgreeting.so.1`, and it is read when `training-hello` starts: the kernel logs a corrupted data block, and the program ends with an I/O error. Before that, the block could not harm. A product decides what follows, for example a restart into the other slot.

**Question 8.** U-Boot refuses the configuration before it looks at the images: the required key does not match the signature. In Step 6, the signature was correct and the data was not. Here the data is correct and the signature is not.

## Notes

- The key is in the device tree of QEMU only for this lab. On a board, use the `u-boot.dtb` that `uboot-sign` creates, and sign U-Boot itself with the tool of the SoC.
- The U-Boot console stays open in the lab, so that you can look around. A product sets `CONFIG_BOOTDELAY=-2` and removes the commands that it does not need.
