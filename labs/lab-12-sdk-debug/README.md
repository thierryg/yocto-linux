# Lab 12. SDK and remote debugging

You build an SDK that matches `training-image`, use it to compile a small CMake program without BitBake, and find a bug in it with a remote debug session on the emulated target.

| | |
|---|---|
| **Chapter** | [Chapter 27](../../book/part-06-application-development/27-sdk.md) and [Chapter 28](../../book/part-06-application-development/28-debugging-profiling.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md), and an SSH client on the host. VS Code only for the optional Step 6 |
| **Result** | Breakpoint hit on target |

`$LABS` is the path to the `labs/` folder of this course. Each step says in which shell to work: the build environment and the SDK environment must never share a shell.

## Step 1. Build the image and the SDK

In the build directory, add this to `conf/local.conf`:

```bitbake
# The debug server on the target, and its port on the host.
IMAGE_INSTALL:append:pn-training-image = " gdbserver"
QB_SLIRP_OPT = "-netdev user,id=net0,hostfwd=tcp:127.0.0.1:2222-:22,hostfwd=tcp:127.0.0.1:1234-:1234"
```

```bash
export LABS=/path/to/labs
bitbake-layers add-layer $LABS/meta-training      # if it is not there yet
bitbake training-image
bitbake -c populate_sdk training-image
ls tmp/deploy/sdk/
```

**Question 1.** Find `libgreeting.so` and `greeting.h` in the file that ends with `.target.manifest`, or rather the package that contains them. Nobody listed this package. Which mechanism added it?

## Step 2. Install the SDK

In a **new** shell, without the build environment:

```bash
sh /path/to/build/tmp/deploy/sdk/oecore-training-image-*.sh -y -d ~/sdk/training
. ~/sdk/training/environment-setup-*
echo $CC
```

**Question 2.** Which parts of `$CC` make this command correct for the target, apart from the name of the compiler?

## Step 3. Build the program

`training-sensor` prints a greeting from the library of `training-hello`, and the average of four samples. In the SDK shell:

```bash
cp -r $LABS/lab-12-sdk-debug/starter/training-sensor/files/training-sensor ~/training-sensor
cd ~/training-sensor
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_FLAGS_DEBUG="-Og -g"
cmake --build build
file build/training-sensor
```

**Question 3.** The `CMakeLists.txt` contains no path and no compiler name. How does CMake find the cross compiler, and why does `find_library` not return a library of the host?

## Step 4. Run it on the target

In the build shell, start the machine:

```bash
runqemu nographic slirp snapshot
```

The image is a compressed file, and `runqemu` accepts it only with `snapshot`. Changes on the target are lost when the machine stops.

In the SDK shell, copy the program and run it:

```bash
alias tssh='ssh -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@127.0.0.1'
tssh 'cat > /tmp/training-sensor && chmod +x /tmp/training-sensor' < build/training-sensor
tssh /tmp/training-sensor
```

The samples are 12, 20, 22, and 26. The average should be 20.00, but the program prints 17.00.

## Step 5. Debug it

Start the server on the target, and leave it running:

```bash
tssh gdbserver :1234 /tmp/training-sensor
```

In a second shell with the SDK environment, in `~/training-sensor`:

```bash
$GDB build/training-sensor
```

```text
(gdb) set sysroot /home/you/sdk/training/sysroots/cortexa57-oe-linux
(gdb) target remote 127.0.0.1:1234
(gdb) break average
(gdb) continue
```

GDB stops in `average()` on the target. Look at the arguments and at the samples, and step through the loop:

```text
(gdb) backtrace
(gdb) print samples[0]@count
(gdb) next
(gdb) print i
```

Repeat `next` until GDB stops in the loop. Before that, `i` has no value yet.

**Question 4.** Which value does `i` have in the first iteration? What is the correction?

**Question 5.** Quit GDB, and repeat the session without `set sysroot`. What does GDB do when it connects, and what would you lose in a backtrace that goes through the C library?

Correct `stats.c`, build, copy, and run the program again. It must print 20.00.

## Step 6. Optional: let `devtool` do it

A program that ships in the image needs a recipe. In the build shell, copy the recipe of this lab into the shared layer, and add its symbols to the image:

```bash
cp -r $LABS/lab-12-sdk-debug/starter/training-sensor $LABS/meta-training/recipes-training/
cat >> conf/local.conf <<'EOF'
IMAGE_INSTALL:append:pn-training-image = " training-sensor"
IMAGE_GEN_DEBUGFS = "1"
IMAGE_CLASSES += "image-combined-dbg"
# Only useful with rm_work: devtool reads the work directory of the image.
RM_WORK_EXCLUDE += "training-image"
EOF
devtool modify --debug-build training-sensor
```

The SSH port of the emulated machine is 2222. In OE-Core 6.0, the `--port` option of `devtool ide-sdk` does not work together with the `gdbserver` configuration. Set the port in `~/.ssh/config` instead:

```text
Host 127.0.0.1
    Port 2222
```

```bash
devtool ide-sdk training-sensor training-image --ide code \
    --target root@127.0.0.1 --no-host-check
code workspace/sources/training-sensor
```

Start the new image with `runqemu`, run the install and deploy task from VS Code, set a breakpoint in `average()`, and start the debugger.

**Question 6.** Compare `.vscode/launch.json` with the commands of Step 5. Where do the sysroot and the path of GDB come from now?

## Check your work

While the machine runs, in any shell:

```bash
SDK=~/sdk/training $LABS/lab-12-sdk-debug/verify.sh
```

The script builds the program with your SDK, copies it to the target, stops at a breakpoint in `average()`, and reads the samples. It starts `gdbserver` through SSH, so port 1234 can stay in use.

## Clean up

Stop the machine with `poweroff` on its console. Remove the lines that you added to `conf/local.conf`. After Step 6:

```bash
devtool reset training-sensor
rm -rf workspace/sources/training-sensor
rm -rf $LABS/meta-training/recipes-training/training-sensor
```

Remove the entry from `~/.ssh/config` too.

Keep the SDK if you want to use it again, or delete `~/sdk/training`. An SDK writes nothing outside its directory.

The answers are in [solution/README.md](solution/README.md).
