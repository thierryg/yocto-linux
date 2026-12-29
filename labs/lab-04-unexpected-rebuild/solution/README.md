# Lab 4. Solution

## Answers

**Question 1.** The first task that ran again is `do_compile`, followed by `do_install` and the packaging tasks. `do_fetch`, `do_unpack`, `do_patch`, and `do_configure` did not run, because they do not use the variable. With `rm_work`, all of them run again, because their results were deleted.

**Question 2.** The line is `Variable TRAINING_BUILD_ID value changed from 'ci-1041' to 'ci-1042'`. `do_install`, `do_package`, and the later tasks changed only because the hash of `do_compile` did.

**Question 3.** The signature no longer depends on the ID, so `do_compile` does not run again. The program keeps the ID of the build that compiled it, and shared state spreads this wrong value to other builds.

**Question 4.** No. `do_configure`, `do_compile`, and `do_install` of `training-greeter` do not run. The libraries and headers of `training-hello` are identical, so `do_populate_sysroot` has the same output hash, and the server returns the previous unified hash.

`do_package`, `do_package_write_ipk`, and the SPDX tasks do run. They depend on `do_packagedata` and on the SPDX documents of `training-hello`, and these changed: the `training-hello-src` package contains `greeting.c`, with the comment, and the package data record the size of each file.

**Question 5.** The library itself, `libgreeting.so.1`. The comment moves every line, and the debug information records line numbers. The linker computes the build ID of the library from its content, and the build ID stays in the file after stripping. The output of `do_populate_sysroot` is therefore different, and everything that links with the library is compiled again.

## The fix

Remove the ID from the recipe, and write it once, in the image. The image is assembled again when the ID changes, which costs seconds instead of a full rebuild of the recipe.

Delete the append file, then add [`build-id.inc`](build-id.inc) to the image with a line at the end of `training-image.bb`:

```bitbake
require build-id.inc
```

The product build should use the `image-buildinfo` class of OE-Core, which does the same job with more fields.
