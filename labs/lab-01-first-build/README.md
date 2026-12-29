# Lab 1. First build and boot

You prepare a build host, create a build directory with `bitbake-setup`, build an image, and boot it in QEMU. Then you explore what the build left on disk. All other labs reuse this build directory.

| | |
|---|---|
| **Chapter** | [Chapter 3](../../book/part-01-foundations/03-host-setup-first-build.md) and [Chapter 4](../../book/part-01-foundations/04-build-directory.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | A supported Linux host with 100 GB of free disk space ([requirements](../README.md)) |
| **Result** | Login prompt in QEMU |

`$LABS` is the path to the `labs/` folder of this course. `$WORK` is a directory of your choice on a local disk with enough free space.

```bash
export LABS=/path/to/labs
export WORK=$HOME/yocto && mkdir -p $WORK
```

## Step 1. Prepare the host

Install the packages. For Ubuntu and Debian:

```bash
sudo apt-get install build-essential chrpath cpio debianutils diffstat file gawk gcc \
    git iputils-ping libacl1 libcrypt-dev locales python3 python3-git python3-jinja2 \
    python3-pexpect python3-pip python3-subunit python3-websockets socat texinfo unzip \
    wget xz-utils zstd
```

For another distribution, use the list in the [reference manual](https://docs.yoctoproject.org/6.0/ref-manual/system-requirements.html). Then check three points that often fail:

```bash
locale --all-locales | grep en_US.utf8    # Must print a line
df -h $WORK                               # Free space
unshare --user --map-root-user --net true && echo "user namespaces: OK"
```

**Question 1.** Why does BitBake need user namespaces, although you never asked for a container?

## Step 2. Create the setup

```bash
cd $WORK
git clone -b 2.18 https://git.openembedded.org/bitbake
./bitbake/bin/bitbake-setup list
./bitbake/bin/bitbake-setup init --non-interactive \
    oe-nodistro-wrynose nodistro machine/qemuarm64
```

Without `--non-interactive`, the tool asks for each choice.

**Question 2.** Which directories did the tool create in `bitbake-builds/`? Where are the layers, the build directory, and the caches?

## Step 3. Load the environment and configure

```bash
cd $WORK/bitbake-builds
. oe-nodistro-wrynose/build/init-build-env
```

The current directory is now the build directory. Run this command in each new terminal.

Enable two fragments. The first restores objects from the public cache of the project. The second allows a root login without a password, for this lab only:

```bash
bitbake-config-build enable-fragment core/yocto/sstate-mirror-cdn
bitbake-config-build enable-fragment core/yocto/root-login-with-empty-password
bitbake-config-build list-fragments
```

> **Note:** If your network is slow, or blocks WebSocket connections, do not enable the first fragment. The build then compiles everything and takes hours.

**Question 3.** In which file did these commands write? Which line sets `MACHINE`? Confirm it with `bitbake-getvar MACHINE`.

## Step 4. Build

```bash
bitbake -n core-image-minimal | tail -n 5    # Dry run: how many tasks?
bitbake core-image-minimal
```

While it runs, find these elements in the output: the build configuration, the "Sstate summary" line, and the running tasks.

**Question 4.** What does the "Sstate summary" line say? What percentage of the wanted objects was found?

When the build is finished, start the same command again.

**Question 5.** How many tasks did not need to run the second time? How does BitBake know?

## Step 5. Boot

```bash
runqemu nographic slirp snapshot
```

`nographic` connects the serial console to your terminal, and `slirp` avoids the need for `sudo`. The image is compressed (`ext4.zst`), and `runqemu` accepts such a file only with `snapshot`: it starts a temporary copy, and your changes are lost when the machine stops. The boot takes from one to a few minutes, because the processor is emulated. Log in as `root`, then look around:

```bash
cat /etc/os-release
uname -a
systemctl --failed
df -h /
```

**Question 6.** Which init system runs? Which file of OE-Core decided it?

Stop the machine with `poweroff`. If the console is blocked, type `Ctrl-A`, then `X`.

## Step 6. Explore the build directory

Answer with the tools, not by guessing:

```bash
ls tmp/deploy/images/qemuarm64/
bitbake-getvar --value -r busybox WORKDIR
oe-pkgdata-util find-path /usr/bin/busybox
```

**Question 7.** Find the size of the root filesystem on the target, the size of the compressed image file, and the number of packages in the image.

**Question 8.** Does the work directory of `busybox` contain its sources? Explain what you see.

**Question 9.** Run `bitbake -c compile -f busybox`, and open `run.do_compile` and `log.do_compile` in the `temp/` directory. Which compiler command was used?

## Step 7. Delete and restore

Measure what `tmp/` is worth:

```bash
du -sh tmp
rm -rf tmp
time bitbake core-image-minimal
```

**Question 10.** How long did the restore take, compared with the first build? Which tasks ran for real?

## Check your work

The script checks the image files, then boots the image and waits for the login prompt. It does not modify the image.

```bash
$LABS/lab-01-first-build/verify.sh
```

On a slow host, set a longer limit in seconds: `LAB_BOOT_TIMEOUT=1200 $LABS/lab-01-first-build/verify.sh`.

## Clean up

Keep this build directory for the other labs. Only the root login must not reach a product:

```bash
bitbake-config-build disable-fragment core/yocto/root-login-with-empty-password
```
