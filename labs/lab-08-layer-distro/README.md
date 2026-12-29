# Lab 8. Create a product layer and distro

You create `meta-acme`, the layer of a fictional gateway product, with its own distro and two images. Then you validate the layer, find a defect that affects other users, and correct it.

| | |
|---|---|
| **Chapter** | [Chapter 17](../../book/part-04-layers-distro-machine-image/17-layer-design.md) and [Chapter 18](../../book/part-04-layers-distro-machine-image/18-distro-configuration.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory that builds an image |
| **Result** | `yocto-check-layer` passes |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course, and `$ACME` is the path to your new layer. Keep the layer after this lab: Lab 9 and the capstone project use it.

## Step 1. Create the layer

```bash
export LABS=/path/to/labs
export ACME=/path/to/meta-acme
bitbake-layers create-layer --priority 10 $ACME
rm -r $ACME/recipes-example
```

Open `$ACME/conf/layer.conf` and compare it with Section 17.1.

**Question 1.** Which name does the layer have for `LAYERDEPENDS` in another layer? Which line defines it?

## Step 2. Write the distro

Create `$ACME/conf/distro/acme.conf` with this specification:

- The name is `ACME Linux`, version `1.0.0`.
- The init system is systemd, set explicitly.
- The product has no display, no sound, and no radio. Remove these features: `3g`, `alsa`, `bluetooth`, `nfc`, `opengl`, `pulseaudio`, `vulkan`, `wayland`, `wifi`, `x11`.
- The kernel series is 6.18.

Before you use the distro, record the present value:

```bash
bitbake-getvar --value DISTRO_FEATURES | tr ' ' '\n' | sort > /tmp/features-before
```

Add the layer, select the distro with a built-in fragment, and compare:

```bash
bitbake-layers add-layer $ACME
bitbake-config-build enable-fragment distro/acme
bitbake-getvar --value DISTRO_FEATURES | tr ' ' '\n' | sort > /tmp/features-after
diff /tmp/features-before /tmp/features-after
```

If `conf/local.conf` assigns `DISTRO` with `=`, delete that line first.

**Question 2.** Replace your opt-out line with `DISTRO_FEATURES:remove = "x11 ..."`. The result is the same. Why is the opt-out still the better choice for a distro? Restore the opt-out after the test.

## Step 3. Add the images

Create these three recipes in `$ACME/recipes-core/`:

| File | Content |
|---|---|
| `packagegroups/packagegroup-acme-base.bb` | `ca-certificates`, `iproute2`, and `procps` |
| `images/acme-image.bb` | The production image: `packagegroup-core-boot` and your package group |
| `images/acme-image-dev.bb` | Requires the production image; adds an SSH server, `strace`, and a root login without a password |

Check the work before you build:

```bash
bitbake -n acme-image-dev | tail -n 5
```

Build the development image and start it:

```bash
bitbake acme-image-dev
runqemu nographic slirp snapshot
```

Log in as `root` and look at `/etc/os-release`. Leave QEMU with `Ctrl-a x`.

**Question 3.** Most packages come from shared state, but `do_compile` of `busybox` runs again. Which change in your distro causes this? Search for `DISTRO_FEATURES` in `busybox.inc`, or use `bitbake-diffsigs`.

## Step 4. Validate the layer

`yocto-check-layer` needs a build directory that does not contain the layer or its distro:

```bash
bitbake-config-build disable-fragment distro/acme
bitbake-layers remove-layer meta-acme
yocto-check-layer $ACME
```

One test fails: the generated layer has no security policy. Write a short `SECURITY.md` that says where to report a vulnerability. Complete the README with a maintainer, an email address, and instructions for patches. Run the script again until the layer passes.

**Question 4.** The script classifies `meta-acme` as a distro layer. What would it report if you added `conf/machine/acme-gateway.conf` to this layer, and where does this file belong?

## Step 5. Introduce a defect, and find it

A colleague wants a legal notice above the login prompt, and sends you an append file:

```bash
mkdir -p $ACME/recipes-core/base-files
cp $LABS/lab-08-layer-distro/starter/base-files_%.bbappend \
   $ACME/recipes-core/base-files/
yocto-check-layer $ACME
```

**Question 5.** Which test fails, and which task does the message name? Who would be affected by this layer?

Correct the append file so that it works only for the distro `acme`. Run the script again.

## Step 6. Use the layer

Enable the layer and the distro again, and build the image:

```bash
bitbake-layers add-layer $ACME
bitbake-config-build enable-fragment distro/acme
bitbake acme-image-dev
runqemu nographic slirp snapshot
```

The notice is above the login prompt.

As an option, read `solution/acme-gateway.conf.json`. It describes the same product for `bitbake-setup`, and a new developer can use it to create a build directory.

## Check your work

```bash
$LABS/lab-08-layer-distro/verify.sh $ACME
```

The script creates a temporary build directory, so yours does not change.

## Clean up

Keep `$ACME`. To return to the previous distro in this build directory:

```bash
bitbake-config-build disable-fragment distro/acme
bitbake-layers remove-layer meta-acme
rm -f /tmp/features-before /tmp/features-after
```
