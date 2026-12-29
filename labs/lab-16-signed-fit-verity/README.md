# Lab 16. Signed FIT image and `dm-verity`

You build an image that boots through a signed FIT image and a `dm-verity` root file system. Then you play the attacker: you change one byte in each part, and check that the device refuses it.

| | |
|---|---|
| **Chapter** | [Chapter 36](../../book/part-08-security-compliance/36-verified-boot.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md), the layer `meta-training`, and 40 GB of free disk space. The kernel is compiled from source |
| **Result** | A modified kernel or root file system is refused |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course, and `$LAYERS` is the directory that contains your `openembedded-core`.

QEMU has no boot ROM with fuses. The lab therefore starts the chain at U-Boot, and trusts U-Boot and its device tree. On a board, the SoC verifies them.

```text
U-Boot + public key  -->  FIT image           -->  initramfs    -->  root file system
(trusted in this lab)     signed configuration     root hash         hash of each block
```

## Step 1. Add the layers

`dm-verity-img` comes from `meta-security`, which needs `meta-oe` for `cryptsetup`:

```bash
export LABS=/path/to/labs
export LAYERS=/path/to/layers
git clone -b wrynose https://git.yoctoproject.org/meta-security $LAYERS/meta-security
git clone -b wrynose https://git.openembedded.org/meta-openembedded $LAYERS/meta-openembedded

bitbake-layers add-layer $LAYERS/meta-openembedded/meta-oe
bitbake-layers add-layer $LAYERS/meta-security
bitbake-layers add-layer $LABS/lab-16-signed-fit-verity/starter/meta-lab16
```

Add `$LABS/meta-training` too, if it is not in the list. Do not clone a layer that you already have.

## Step 2. Create the keys

```bash
$LABS/lab-16-signed-fit-verity/starter/gen-keys.sh lab16-keys
echo 'require conf/lab16.inc' >> conf/local.conf
```

**Question 1.** Read `gen-keys.sh`. Name two reasons why these keys are not acceptable for a product.

Read `meta-lab16/conf/lab16.inc`. It contains the complete configuration of the chain.

**Question 2.** Which setting puts the root hash into the signed part? What would happen if the root hash were in a text file on the boot partition?

## Step 3. Build

```bash
bitbake training-verity-image
ls -l tmp/deploy/images/qemuarm64/ | grep -E 'fitImage|verity|wic'
```

The kernel is compiled, because the standard configuration of `qemuarm64` does not include `dm-verity`.

Look at the FIT image:

```bash
bitbake -c addto_recipe_sysroot u-boot-tools-native
oe-run-native u-boot-tools-native uboot-dumpimage -l \
    tmp/deploy/images/qemuarm64/fitImage
```

**Question 3.** Which elements does the signature of the configuration cover? Why is a signature for each image not enough?

## Step 4. Give the key to U-Boot

OE-Core adds the public key to `u-boot.dtb`. A board uses this file. The QEMU machine `virt` passes its **own** device tree to U-Boot, without your key. The script takes this device tree from QEMU and adds the key:

```bash
$LABS/lab-16-signed-fit-verity/starter/make-dtb.sh lab16-keys lab16-dev lab16.dtb
```

**Question 4.** Start the image without the parameter `-dtb` of the next step. Does U-Boot refuse it? What does this teach you about the tests of a real board?

## Step 5. Boot

```bash
runqemu training-verity-image wic nographic slirp snapshot \
    qemuparams="-dtb $PWD/lab16.dtb"
```

With `snapshot`, QEMU does not write to the image file. Look for the signature check of U-Boot in the output. Then log in as `root`:

```bash
mount | grep ' / '               # The source must be /dev/mapper/rootfs
touch /test                      # Must fail
```

If `/` is on `/dev/vda2`, `dm-verity` is not active, although every signature was correct. Always check this point.

**Question 5.** Which device is mounted on `/`? Which program opened it, and where did it find the root hash?

Stop with `poweroff`.

## Step 6. Attack the kernel

`tamper.py` copies the disk image and changes one byte in the copy:

```bash
D=tmp/deploy/images/qemuarm64
I=$D/training-verity-image-qemuarm64.rootfs
python3 $LABS/lab-16-signed-fit-verity/starter/tamper.py fit \
    $I.wic $D/tampered-fit.rootfs.wic
runqemu $I.qemuboot.conf $D/tampered-fit.rootfs.wic nographic slirp snapshot \
    qemuparams="-dtb $PWD/lab16.dtb"
```

**Question 6.** What does U-Boot print? Which check fails: the hash of the kernel, or the signature?

Stop QEMU with `Ctrl-A`, then `X`.

## Step 7. Attack the root file system

```bash
python3 $LABS/lab-16-signed-fit-verity/starter/tamper.py rootfs \
    $I.wic $D/tampered-rootfs.rootfs.wic
runqemu $I.qemuboot.conf $D/tampered-rootfs.rootfs.wic nographic slirp snapshot \
    qemuparams="-dtb $PWD/lab16.dtb"
```

The changed byte is in the library `libgreeting.so.1`, used by the program `training-hello`. Log in and start the program:

```bash
training-hello
dmesg | grep verity
```

**Question 7.** The system starts although it was modified. Is this a failure of the protection? When does the kernel detect the change?

## Step 8. Sign with another key

A second person creates a key and signs the FIT image again. Everything in it is valid, except the owner of the key:

```bash
$LABS/lab-16-signed-fit-verity/starter/gen-keys.sh other-keys
$LABS/lab-16-signed-fit-verity/starter/make-dtb.sh other-keys lab16-dev other.dtb
runqemu training-verity-image wic nographic slirp snapshot \
    qemuparams="-dtb $PWD/other.dtb"
```

Here the device trusts the other key, and your image is the foreign one. The result is the same.

**Question 8.** What does U-Boot do? Which message is different from Step 6?

## Check your work

```bash
$LABS/lab-16-signed-fit-verity/verify.sh
```

The script starts QEMU four times: the correct image, the two modified ones, and the wrong key. Without KVM, it takes some minutes.

## Clean up

```bash
rm -r lab16-keys other-keys lab16.dtb other.dtb
rm tmp/deploy/images/qemuarm64/tampered-*.rootfs.wic
bitbake-layers remove-layer meta-lab16 meta-security
```

Remove the `require` line from `conf/local.conf`. Never reuse the keys.
