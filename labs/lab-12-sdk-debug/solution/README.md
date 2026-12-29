# Lab 12. Solution

## Answers

**Question 1.** The package is `training-hello-dev`. The SDK of an image installs the packages of the image in its target sysroot, and `SDKIMAGE_FEATURES` contains `dev-pkgs` by default. This feature adds the `-dev` package of each installed package.

**Question 2.** `--sysroot` selects the headers and libraries of the target. The options `-march`, `-mcpu`, or similar select the processor of the machine. Without them, the compiler uses its defaults and may produce code for another processor or link against nothing at all.

**Question 3.** The environment script exports `CC`, `CFLAGS`, and `CMAKE_TOOLCHAIN_FILE`, and CMake reads all three. The toolchain file sets `CMAKE_FIND_ROOT_PATH` to the target sysroot, and restricts the search for libraries and headers to it.

**Question 4.** `i` is 1, so the loop skips the first sample. The sum is 68 instead of 80, and 68 / 4 is 17. The loop must start at 0: see [`stats.c`](stats.c).

**Question 5.** GDB reads the libraries from the target through the connection, with the prefix `target:`, and warns that file transfers from remote targets can be slow. This is slow, and the files are stripped. The frames inside the C library then have no source lines, and GDB may not be able to unwind through them correctly.

**Question 6.** `devtool` computes them. The debugger is the `gdb-cross` built for this machine. The sysroot is the directory with the installed files of the recipe, so GDB uses the program that you have just compiled. The symbols of the libraries come from the debug file system of the image, through `additionalSOLibSearchPath`.

## The debug session

[`debug.gdb`](debug.gdb) contains the commands of Step 5 for a session without input. `verify.sh` uses it.

The faulty loop is a good example of a bug that no compiler warning reports, and that a unit test finds in a second. In a real project, add a test of `average()` and run it as a `ptest` ([Chapter 30](../../../book/part-07-quality-ci/30-automated-testing.md)).
