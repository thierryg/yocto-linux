# Lab 5. Write a recipe from scratch

You package `boardinfo`, a small C program with a makefile that was written for native builds. Each error of the build leads to one line of the recipe.

| | |
|---|---|
| **Chapter** | [Chapter 10](../../book/part-03-recipes-packaging/10-recipe-anatomy.md) and [Chapter 11](../../book/part-03-recipes-packaging/11-task-pipeline.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory that builds an image |
| **Result** | Program packaged and running on the target |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course. If your configuration inherits `rm_work`, add `RM_WORK_EXCLUDE += "boardinfo"` to `conf/local.conf` to keep the logs.

## Step 1. Read the sources

```bash
export LABS=/path/to/labs
cat $LABS/lab-05-recipe/starter/boardinfo-1.0/README
cat $LABS/lab-05-recipe/starter/boardinfo-1.0/Makefile
```

**Question 1.** Which lines of the makefile are a problem for a cross build? Write down your prediction before you start.

## Step 2. Create a minimal recipe

Add the shared layer if it is not there yet, and pack the sources as an upstream release archive:

```bash
bitbake-layers add-layer $LABS/meta-training
R=$LABS/meta-training/recipes-training/boardinfo
mkdir -p $R/files
tar -C $LABS/lab-05-recipe/starter -czf $R/files/boardinfo-1.0.tar.gz boardinfo-1.0
```

Create `$R/boardinfo_1.0.bb`:

```bitbake
SUMMARY = "Board identification tool"
LICENSE = "MIT"

SRC_URI = "file://${BP}.tar.gz"

do_install() {
    oe_runmake install DESTDIR=${D}
}
```

```bash
bitbake boardinfo
```

**Question 2.** Which task fails, and what does it ask for?

Add the missing line with a checksum of 32 zeros, and build again. The error gives you the right checksum. Read the `LICENSE` file, then use the value.

**Question 3.** The recipe does not set `S`. Why does BitBake find the sources?

## Step 3. Use the cross compiler

Build again. This time the program compiles, but a later task fails.

**Question 4.** Read the error of `do_package`, then the compiler line in `log.do_compile`. What went wrong, and why was it not detected earlier?

**Question 5.** The task has `CC` in its environment, with the cross compiler. Why does `make` ignore it?

Pass the compiler on the command line of `make`:

```bitbake
EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}' 'CPPFLAGS=${CPPFLAGS}'"
```

Build again. Two more QA errors appear, one after the other: correct the first one to see the second.

**Question 6.** Which line of the makefile causes each error? Correct both with `EXTRA_OEMAKE`. Do not change the makefile, and do not use `INSANE_SKIP`.

## Step 4. Add an optional feature

`WITH_JSON=1` adds an option that prints JSON. It needs the `json-c` library, which the makefile finds with `pkg-config`.

Make it a feature that a distro can switch off:

- Declare it with `PACKAGECONFIG`, and enable it by default.
- The build uses the `pkg-config` of the target sysroot.
- With the feature disabled, the recipe does not depend on `json-c`.

**Question 7.** Which class do you need? What does the build do without it?

Test both cases. To disable the feature for one build, add this line to `conf/local.conf`, and remove it afterwards:

```bitbake
PACKAGECONFIG:pn-boardinfo = ""
```

## Step 5. Inspect the package

An administrator may edit `/etc/boardinfo.conf`. Declare it as a configuration file. Then look at the result:

```bash
bitbake boardinfo
oe-pkgdata-util list-pkg-files -p boardinfo
oe-pkgdata-util read-value RDEPENDS boardinfo
```

**Question 8.** You never wrote a runtime dependency. Where does the one on `json-c` come from?

## Step 6. Run it on the target

```bash
echo 'IMAGE_INSTALL:append = " boardinfo"' >> conf/local.conf
bitbake training-image
runqemu training-image nographic slirp snapshot
```

Log in as `root`:

```bash
boardinfo
boardinfo --json
```

Leave QEMU running for the check, or stop it with `poweroff`.

## Check your work

```bash
$LABS/lab-05-recipe/verify.sh
```

With QEMU running, add the SSH arguments to test the program too:

```bash
$LABS/lab-05-recipe/verify.sh -p 2222 root@localhost
```

Compare your recipe with the [solution](solution/README.md).

## Clean up

```bash
sed -i '/boardinfo/d' conf/local.conf
rm -r $LABS/meta-training/recipes-training/boardinfo
```
