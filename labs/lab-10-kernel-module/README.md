# Lab 10. Kernel fragment and external module

You add a software watchdog to the kernel with a configuration fragment that contains two mistakes, and let the audit task find them. Then you package an external module, load it at boot, and check it on the target.

| | |
|---|---|
| **Chapter** | [Chapter 24](../../book/part-05-bsp-boot/24-linux-kernel.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory that builds an image |
| **Result** | Image with `softdog` and an external module that loads at boot |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

> **Note:** This lab compiles a kernel, even with a shared state mirror. The kernel recipe needs several gigabytes of disk space, and the first compilation takes the longest part of the lab. Start Step 1 before you read the rest.

## Step 1. Create a layer with the fragment

```bash
export LABS=/path/to/labs
bitbake-layers add-layer $LABS/meta-training
bitbake-layers create-layer ../meta-lab10
rm -r ../meta-lab10/recipes-example
bitbake-layers add-layer ../meta-lab10

mkdir -p ../meta-lab10/recipes-kernel/linux/files
cp $LABS/lab-10-kernel-module/starter/linux/watchdog.cfg \
   ../meta-lab10/recipes-kernel/linux/files/
```

Write `recipes-kernel/linux/linux-yocto_%.bbappend` in your layer. It must add `watchdog.cfg` to `SRC_URI`.

## Step 2. Audit the configuration

```bash
bitbake linux-yocto -c kernel_configcheck -f
```

**Question 1.** Does the build fail? Which of the three options does the audit report?

Compare with the final configuration:

```bash
bitbake-getvar --value -r linux-yocto B
grep -E 'WATCHDOG_SYSFS|SOFT_WATCHDOG' <that directory>/.config
```

One more option is missing, and the audit did not say so. By default, it reports a lost value only for options that are classified as **hardware**, and a `.cfg` file in `SRC_URI` is not. Classify the fragment. Create this tree in place of `files/watchdog.cfg`:

```text
recipes-kernel/linux/files/lab10-kmeta/features/watchdog/
├── watchdog.cfg
└── watchdog.scc
```

```text
# watchdog.scc
define KFEATURE_DESCRIPTION "Software watchdog with pretimeout"
define KFEATURE_COMPATIBILITY all

kconf hardware watchdog.cfg
```

In the append file, add the directory `lab10-kmeta` to `SRC_URI` as kernel metadata, and the feature to `KERNEL_FEATURES`. Section 24.3 shows the syntax. Then run the audit again.

**Question 2.** The audit now prints two warnings. What is wrong with each of the two options, and which option do you need to add?

Correct the fragment until the audit reports nothing. The result must be: attributes visible in sysfs, and `softdog` as a module with pretimeout support.

## Step 3. Write the module recipe

```bash
mkdir -p ../meta-lab10/recipes-kernel/training-beat
cp -r $LABS/lab-10-kernel-module/starter/training-beat/files \
   ../meta-lab10/recipes-kernel/training-beat/
```

Read `training_beat.c`. The module counts beats, and its parameter `interval` sets the number of seconds between two of them.

Write `training-beat_1.0.bb`. Requirements:

1. It uses the class `module`.
2. The module loads at boot, without any action by a user.
3. The interval is 2 seconds on the target, without a change to the C file.
4. BitBake finds this recipe when an image asks for `kernel-module-training-beat`. Section 24.4 explains why this is not automatic.

```bash
bitbake -n training-beat | grep linux-yocto
bitbake training-beat
```

**Question 3.** Which kernel task does the module need, and why does shared state not provide its result?

```bash
oe-pkgdata-util list-pkgs -p training-beat
oe-pkgdata-util list-pkg-files kernel-module-training-beat
```

**Question 4.** What does the package `training-beat` contain? Why do you use `kernel-module-training-beat` in an image and not the name with the version?

## Step 4. Build and boot the image

Create `recipes-images/images/lab10-image.bb` in your layer. It requires `recipes-training/images/training-image.bb` and adds both modules.

```bash
bitbake lab10-image
runqemu nographic slirp snapshot lab10-image
```

The disk image is compressed with zstd, which `runqemu` accepts only with `snapshot`. Changes on the target are therefore lost when QEMU stops. Log in as `root`, then:

```bash
# On the target
lsmod
cat /sys/module/training_beat/parameters/interval
cat /sys/module/training_beat/parameters/count
dmesg | grep training_beat
modinfo softdog | head -3
```

**Question 5.** `training_beat` is loaded, but `softdog` is not. In which recipe would you set `KERNEL_MODULE_AUTOLOAD` for `softdog`, and why not in the image recipe?

**Question 6.** You release an image with a new kernel version and update only the kernel packages on a device. What happens to `training_beat`?

## Check your work

In the build directory:

```bash
$LABS/lab-10-kernel-module/verify.sh
```

While QEMU runs, the script can also check the target over SSH:

```bash
TARGET="ssh -p 2222 -o StrictHostKeyChecking=no root@localhost" \
  $LABS/lab-10-kernel-module/verify.sh
```

## Clean up

```bash
bitbake-layers remove-layer meta-lab10
rm -r ../meta-lab10
bitbake -c clean linux-yocto
```
