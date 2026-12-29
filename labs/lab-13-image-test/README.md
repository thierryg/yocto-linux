# Lab 13. Automated image test

You write a runtime test for `training-hello`, and let `testimage` boot the image and run it. Then you break the image on purpose, to see that the test notices.

| | |
|---|---|
| **Chapter** | [Chapter 30](../../book/part-07-quality-ci/30-automated-testing.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md), and an SSH client (`ssh`, `scp`) on the build host |
| **Result** | Custom OEQA test passes in `testimage` |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

## Step 1. Enable `testimage`

Add the shared layer, and the settings of the lab:

```bash
export LABS=/path/to/labs
bitbake-layers add-layer $LABS/meta-training      # if it is not there yet
cat >> conf/local.conf <<'EOF'
IMAGE_CLASSES += "testimage"
TEST_SUITES = "ping ssh"
TEST_RUNQEMUPARAMS = "slirp nographic"
TEST_QEMUBOOT_TIMEOUT = "600"
EOF
bitbake training-image
bitbake -c testimage training-image
```

**Question 1.** `testimage` logs in as `root` without a password. Which lines of `training-image.bb` allow this, and what would happen without them?

**Question 2.** Why does the lab use `slirp`, and what does `runqemu` do without it?

## Step 2. Write the test

Copy the starter file into the layer:

```bash
mkdir -p $LABS/meta-training/lib/oeqa/runtime/cases
cp $LABS/lab-13-image-test/starter/training_hello.py \
   $LABS/meta-training/lib/oeqa/runtime/cases/
```

Complete the five points marked `TODO`:

1. The tests run only after `ssh.SSHTest.test_ssh` has passed.
2. The test **fails** when `training-hello` is not in the image.
3. `test_default_greeting` checks the exit status and the output `Hello, Yocto!`.
4. `test_named_greeting` passes the argument `Ada Lovelace`, with the space.
5. `test_library_from_libdir` checks that `libgreeting.so.1` is in the `libdir` of the build, without writing `/usr/lib` in the test.

## Step 3. Run it

Add the module to the list, and run the tests again:

```bash
sed -i 's/^TEST_SUITES = .*/TEST_SUITES = "ping ssh training_hello"/' conf/local.conf
bitbake -c testimage training-image
resulttool report tmp/log/oeqa/testresults.json
```

**Question 3.** Write `training-hello` instead of `training_hello` in `TEST_SUITES`. What does the task report? How would you protect a pipeline against this error?

## Step 4. Break the image

Remove the program from the image without touching the recipe:

```bash
echo 'IMAGE_INSTALL:remove:pn-training-image = "training-hello"' >> conf/local.conf
bitbake training-image
bitbake -c testimage training-image
```

**Question 4.** Which tests fail, and which are skipped? Replace `OERequirePackage` with `OEHasPackage` and repeat: what does the task report now, and why is this dangerous for a product?

Remove the last line of `conf/local.conf`, restore `OERequirePackage`, and build the image again.

## Check your work

```bash
$LABS/lab-13-image-test/verify.sh
```

The script runs `testimage`, and reads the result of the three tests from `testresults.json`.

## Clean up

```bash
rm -r $LABS/meta-training/lib/oeqa
```

Remove the four lines of Step 1 from `conf/local.conf`, or keep them for [Lab 14](../lab-14-ci-cache/README.md). The answers are in [solution/README.md](solution/README.md).
