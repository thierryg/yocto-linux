# Lab 17. A/B update with rollback

You build a device with two system slots, install a signed update with RAUC, and boot into it. Then you install an update that is correctly signed but broken, and watch the device return to the old version by itself.

| | |
|---|---|
| **Chapter** | [Chapter 37](../../book/part-08-security-compliance/37-ota-updates.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 9](../lab-09-ab-disk-image/README.md) for the A/B layout, the layer `meta-training`, and 40 GB of free disk space. The kernel is compiled from source |
| **Result** | Update installed, then automatic rollback of a broken one |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course, and `$LAYERS` is the directory that contains your `openembedded-core`.

| Partition | Content |
|---|---|
| `boot` (`vda1`) | `boot.scr` and the two copies of the U-Boot environment |
| `rootfs-a` (`vda2`) | Slot A: root file system and kernel |
| `rootfs-b` (`vda3`) | Slot B |
| `data` (`vda4`) | Persistent data, shared by both slots |

## Step 1. Add the layers and the keys

```bash
export LABS=/path/to/labs
export LAYERS=/path/to/layers
git clone -b wrynose https://github.com/rauc/meta-rauc.git $LAYERS/meta-rauc
bitbake-layers add-layer $LAYERS/meta-rauc
bitbake-layers add-layer $LABS/lab-17-ab-update/starter/meta-lab17

$LABS/lab-17-ab-update/starter/gen-keys.sh lab17-keys
echo 'require conf/lab17.inc' >> conf/local.conf
```

Add `$LABS/meta-training` too, if it is not in the list. If you did Lab 16, remove its layers and its `require` line first.

**Question 1.** The script creates a CA and a signing certificate. Which files are in the image, which are used by the build, and which one would never be on a build machine in a company?

## Step 2. Describe the slots

Complete `meta-lab17/recipes-core/rauc/files/system.conf`:

- The bootloader is U-Boot, and only the bundle format `verity` is accepted.
- The data directory is `/data/rauc`.
- The two slots are `rootfs.0` and `rootfs.1`, with the boot names `A` and `B`.

**Question 2.** Why is the data directory not in the root file system?

## Step 3. Write the boot script

Complete `meta-lab17/recipes-bsp/lab17-bootscript/files/boot.cmd`. For the first slot of `BOOT_ORDER` that has attempts left, the script must:

1. Decrement `BOOT_A_LEFT` or `BOOT_B_LEFT`.
2. Set `bootargs` with `root=`, `ro`, `panic=5`, and `rauc.slot=`.
3. Save the environment.
4. Load `/boot/Image` from the partition of the slot, and start it.

If no slot has attempts left, it sets both counters to 3, saves, and resets.

The starter already contains the first-boot case: when `BOOT_ORDER` is empty, it saves the environment once more. `saveenv` writes only one of the two copies each time, and `fw_printenv` fails in Linux as long as one file is missing.

Use the [solution](solution/README.md) if you are stuck for more than 20 minutes: the subject is the update, not the syntax of U-Boot.

**Question 3.** What happens to a device whose kernel hangs, if the script saves the environment only when the boot succeeds?

## Step 4. Build and start the device

```bash
bitbake training-ota-image
D=tmp/deploy/images/qemuarm64
cp $D/training-ota-image-qemuarm64.rootfs.wic $D/lab17-factory.rootfs.wic
cp $D/lab17-factory.rootfs.wic $D/lab17-device.rootfs.wic
```

The first copy is the state of a new device. The second one is your device. The next build replaces the original.

```bash
runqemu $D/training-ota-image-qemuarm64.rootfs.qemuboot.conf \
    $D/lab17-device.rootfs.wic nographic slirp \
    qemuparams="-action reboot=reset"
```

Do **not** use `snapshot` here: the device must remember its state. Without the last option, QEMU stops when the system reboots.

Look at the lines that begin with `LAB17:` during the boot.

> **Note:** The console can also show `FAILED` for "Enable Persistent Storage in systemd-networkd". The root is read-only, and this unit does not wait until `/var/lib` is writable. It does not affect this lab. [Lab 19](../lab-19-capstone/solution/README.md) corrects it.

Then log in as `root`:

```bash
cat /etc/lab17-version
rauc status
fw_printenv BOOT_ORDER BOOT_A_LEFT BOOT_B_LEFT
```

**Question 4.** U-Boot wrote `BOOT_A_LEFT=2` before it started the kernel. Which value do you read now, and which program changed it?

## Step 5. Build and install an update

Use a second terminal with the build environment. Increase the version, and build a bundle:

```bash
echo 'LAB17_VERSION = "2.0"' >> conf/local.conf
bitbake training-bundle
cd tmp/deploy/images/qemuarm64 && python3 -m http.server 8000
```

From the QEMU machine, the host has the address `10.0.2.2`:

```bash
cd /data
wget http://10.0.2.2:8000/training-bundle-qemuarm64.raucb
rauc info training-bundle-qemuarm64.raucb
rauc install training-bundle-qemuarm64.raucb
fw_printenv BOOT_ORDER BOOT_A_LEFT BOOT_B_LEFT
reboot
```

**Question 5.** Which slot did RAUC write? What did it change in the environment, and in which order did it do these things?

After the reboot, check the version and the slot:

```bash
cat /etc/lab17-version
rauc status
```

## Step 6. Refuse a foreign bundle

Sign the same content with another CA, on the host:

```bash
$LABS/lab-17-ab-update/starter/gen-keys.sh other-keys
bitbake -c addto_recipe_sysroot rauc-native
oe-run-native rauc-native rauc resign --no-verify \
    --cert=other-keys/signing.cert.pem --key=other-keys/signing.key.pem \
    --signing-keyring=other-keys/ca.cert.pem \
    tmp/deploy/images/qemuarm64/training-bundle-qemuarm64.raucb \
    tmp/deploy/images/qemuarm64/foreign.raucb
```

Download `foreign.raucb` on the device, and try to install it.

`--no-verify` skips the check of the original bundle. An attacker would do the same.

**Question 6.** Which message do you get? Was something written to the inactive slot?

## Step 7. Install a broken update

This bundle has a valid signature. The system in it starts, but its application does not:

```bash
bitbake training-bundle-bad
```

On the device:

```bash
cd /data && rm -f *.raucb
wget http://10.0.2.2:8000/training-bundle-bad-qemuarm64.raucb
rauc install training-bundle-bad-qemuarm64.raucb
reboot
```

Do not touch the console. Count the lines that begin with `LAB17:`.

**Question 7.** How many times does the device try the new version? Which unit causes each reboot, and which one never runs?

When the login prompt returns, check the version and `rauc status`.

**Question 8.** The health check tests three things. Name one important failure that it does not detect, and write the test for it.

## Check your work

```bash
$LABS/lab-17-ab-update/verify.sh
```

The script starts from a copy of the version 1.0 disk image, and does Steps 4, 5, and 7 without help. It also does Step 6 if `foreign.raucb` exists. The processor is emulated: the script took about 6 minutes on the test machine. Stop your own QEMU first.

## Clean up

```bash
rm -r lab17-keys other-keys
rm tmp/deploy/images/qemuarm64/lab17-*.wic tmp/deploy/images/qemuarm64/*.raucb
bitbake-layers remove-layer meta-lab17 meta-rauc
```

Remove the lines of Lab 17 from `conf/local.conf`.
