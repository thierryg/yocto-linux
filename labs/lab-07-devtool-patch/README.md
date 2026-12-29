# Lab 7. Patch with devtool

`training-hello` reports success even when it cannot write its output. You correct it in a Git tree with `devtool`, test it, and store the fix as a patch in a layer of your own.

| | |
|---|---|
| **Chapter** | [Chapter 15](../../book/part-03-recipes-packaging/15-patches-devtool.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory that builds `training-image` |
| **Result** | Clean patch stored in the layer |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

## Step 1. Reproduce the problem

Start the image, log in as `root`, and leave QEMU running:

```bash
export LABS=/path/to/labs
bitbake-layers add-layer $LABS/meta-training    # if it is not there yet
bitbake training-image
runqemu training-image nographic slirp snapshot
```

On the target, `/dev/full` behaves like a full disk:

```bash
training-hello > /dev/full; echo "status $?"
```

The greeting is lost, but the status is 0. A script that calls the program sees no error.

**Question 1.** Read `greeting.c` in `$LABS/meta-training/recipes-training/training-hello/files/`. The code checks the result of `printf()`. Why does it miss the error?

## Step 2. Get a source tree

Treat `meta-training` as a layer from a supplier: you do not edit it. In a second terminal, load the build environment, and create your own layer:

```bash
export LABS=/path/to/labs
bitbake-layers create-layer --add-layer meta-fixes
devtool modify training-hello
git -C workspace/sources/training-hello log --oneline
cat workspace/appends/training-hello_1.0.bbappend
```

**Question 2.** What does the append file in the workspace change? What happens to `do_fetch`, `do_unpack`, and `do_patch`?

## Step 3. Fix and test

Correct `greeting_print()` in `workspace/sources/training-hello/greeting.c`: it must return -1 when the text does not reach the output. Two lines are enough.

```bash
devtool build training-hello
devtool deploy-target -c -P 2222 training-hello root@localhost
```

Run the test of Step 1 again on the target. The status must be 1. Then restore the original files:

```bash
devtool undeploy-target -c -P 2222 training-hello root@localhost
```

**Question 3.** While the fixed files are on the target, does the package list of the image (`tmp/deploy/images/qemuarm64/*.manifest`) show a difference? What follows for a bug report that is based on this device?

## Step 4. Commit

```bash
cd workspace/sources/training-hello
git diff
git commit -a -s
cd -
```

Write a real message: a subject with a prefix (`greeting: ...`), then the reason in one or two sentences. Leave out `Upstream-Status` for now.

`-s` needs your name and address in the Git configuration. Set them if Git asks.

## Step 5. Write the patch to your layer

```bash
devtool finish training-hello meta-fixes
```

**Question 4.** The command refuses to run, although your change is committed. Which files does it complain about, and why are they in the source tree?

Remove them, and try again:

```bash
git -C workspace/sources/training-hello clean -n     # shows what would be deleted
git -C workspace/sources/training-hello clean -f
devtool finish training-hello meta-fixes
find meta-fixes/recipes-training -type f
bitbake training-hello
```

**Question 5.** Which files did `devtool finish` create? Why is `meta-training` unchanged?

**Question 6.** The build stops. Which check complains, in which task?

Add the missing line to the patch. For this exercise, the fix is not sent yet: use `Pending`, and give the reason in brackets. Place the line above `Signed-off-by`, and build again.

**Question 7.** What would you change in your habits so that the line is there from the start?

## Check your work

```bash
$LABS/lab-07-devtool-patch/verify.sh
```

Compare your patch with the [solution](solution/README.md).

## Clean up

```bash
bitbake-layers remove-layer meta-fixes
rm -r meta-fixes
rm -rf workspace/attic
```
