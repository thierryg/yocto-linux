# Lab 7. Solution

Files: [the append file](meta-fixes/recipes-training/training-hello/training-hello_%25.bbappend) and [the patch](meta-fixes/recipes-training/training-hello/training-hello/0001-greeting-report-write-errors.patch), as they are in `meta-fixes` at the end of the lab. To use them:

```bash
cp -r $LABS/lab-07-devtool-patch/solution/meta-fixes/recipes-training meta-fixes/
```

## Answers

1. The standard output is buffered. `printf()` copies the text to memory and succeeds. The write happens when the program exits, and nobody checks its result. The fix forces the write and checks it:

   ```c
   int greeting_print(const char *name)
   {
   	if (printf("Hello, %s!\n", name) < 0)
   		return -1;
   	return fflush(stdout) ? -1 : 0;
   }
   ```

   On a terminal, the output is line-buffered, so the write happens at once. The bug appears only with a file or a pipe.

2. It inherits `externalsrc` and sets `EXTERNALSRC` to your tree. The class removes `do_fetch`, `do_unpack`, and `do_patch` for this recipe, because the sources are already there. `EXTERNALSRC_BUILD` has the same value, since this recipe builds in its source directory.

3. No. `deploy-target` copies files over SSH, and neither the manifest nor a package database on the device changes. The device looks like a released image but does not behave like one. Run `undeploy-target`, or write the image again, before you report anything.

4. `libgreeting.so.1` and `training-hello`, the results of the build. The recipe uses a plain makefile, so `B` is equal to `S`, and the compiler writes to your tree. `devtool` cannot know that you do not want these files. Recipes with a separate build directory, such as those that use `cmake`, do not have this problem.

5. An append file, `training-hello_%.bbappend`, and one patch in a directory next to it. The recipe belongs to `meta-training`, and you named another layer as the destination, so `devtool` extends the recipe instead of editing it. The `%` makes the append file valid for all versions. Your source tree is now in `workspace/attic/sources/`.

6. `do_patch` fails with *Missing Upstream-Status in patch*, from the `patch-status` check:

   ```text
   Upstream-Status: Pending [course exercise, not sent yet]
   Signed-off-by: Course Participant <participant@example.com>
   ```

7. Put `Upstream-Status` in the commit message. `devtool finish` copies the message to the patch file. When you edit only the patch, the next `devtool modify` and `finish` keep the line, because the message comes from the patch.

## What a reviewer looks at

- The patch does one thing, and its message gives the reason, not only the change.
- `Upstream-Status: Pending` is a debt. For a real component, send the patch, and replace the value with `Submitted` and a link.
- The append file has no effect other than the patch.
