# Chapter 29. Build quality

BitBake can check its own output. This chapter explains the QA checks and how to treat their exceptions, how to see what changed between two builds, how to prove that a build is reproducible, and where the build time goes.

## Objectives

After this chapter, you can:

- Read a QA message, find its cause, and decide between a fix and a documented exception.
- Set a stricter QA policy for your own layers than for third-party ones.
- Compare the content of two images or two package sets.
- Check that a recipe is reproducible, and find the cause when it is not.
- Compare the statistics of two builds, and find the tasks that got slower.

## 29.1 `insane.bbclass`: `ERROR_QA`, `WARN_QA`, and `INSANE_SKIP` discipline

The `insane` class is active in every build. It adds checks at several points of the pipeline: `do_recipe_qa` checks the metadata before anything runs, functions after `do_patch`, `do_configure`, and `do_populate_lic` check the patches, the options, and the licenses, and `do_package_qa` checks the final packages. All checks report in the same format:

```text
ERROR: training-hello-1.0-r0 do_package_qa: QA Issue: File /usr/bin/training-hello in package training-hello contains reference to TMPDIR [buildpaths]
ERROR: training-hello-1.0-r0 do_package_qa: Fatal QA errors were found, failing task.
```

The word in brackets is the name of the check. Two variables decide what happens:

- A check in `ERROR_QA` fails the task.
- A check in `WARN_QA` prints a warning, and the build continues.
- A check in neither list only leaves a note in the log of the task.

Some checks that you will meet often:

| Check | Meaning | Usual fix |
|---|---|---|
| `installed-vs-shipped` | `do_install` created a file that no package contains | Add it to `FILES`, or do not install it |
| `buildpaths` | A file contains the path of the build directory | Pass the prefix map options, or remove the path from the generated file |
| `ldflags` | The binary was linked without `LDFLAGS` | Make the build system use the variable |
| `already-stripped` | The upstream build strips the binary, so `-dbg` is empty | Disable stripping in the upstream build |
| `file-rdeps` | A file needs a library or an interpreter that no dependency provides | Add the package to `RDEPENDS` |
| `dev-so` | A `.so` link is in the main package | Correct `FILES`, or the versioning of the library |
| `patch-status` | A patch has no valid `Upstream-Status` line | Add the line ([Chapter 15](../part-03-recipes-packaging/15-patches-devtool.md)) |

> **Legacy LTS (5.0):** Many of these checks, such as `buildpaths` and `libdir`, were warnings, and `patch-status` applied to OE-Core only. In 6.0 almost all of them are errors, and `WARN_QA` holds only a few names. Expect new failures when you migrate a layer, and fix them on 5.0 first by moving the checks to `ERROR_QA` there.

### Policy for your layers

The override `layer-<collection>` applies a setting to the recipes of one layer. Use it to be strict where you own the code:

```bitbake
# conf/distro/acme.conf

# Our recipes: no 32-bit time interfaces in new code.
WARN_QA:remove:layer-meta-acme = "32bit-time"
ERROR_QA:append:layer-meta-acme = " 32bit-time"
```

Do not move checks from `ERROR_QA` to `WARN_QA` for the whole build to get past one bad recipe. The warning drowns in the output, and the next recipe with a real problem passes too.

### Exceptions

`INSANE_SKIP` disables a check for one package:

```bitbake
# Vendor library, delivered as a binary without debug information.
# Asked for an unstripped version: ticket ACME-1042. Review at the next SDK.
INSANE_SKIP:${PN} += "already-stripped"
```

An exception is acceptable when these four conditions are true:

1. You know the cause, not only the message.
2. The fix is not in your hands, or it costs more than the risk.
3. The scope is minimal: one check and one package. `INSANE_SKIP` without a package name applies to all of them.
4. A comment gives the reason and the date or event of the next review.

Prebuilt binaries justify most legitimate exceptions. For code that you compile, there is almost always a real fix. Search for exceptions in reviews, and count them in your layers from time to time:

```bash
# In the directory of your layers
git grep -n "INSANE_SKIP" -- '*.bb' '*.bbappend' '*.inc'
```

```mermaid
flowchart TD
    A["QA failure: find the file<br/>and the package"] --> C(["Do you build this file<br/>from source?"])
    C -->|Yes| D(["Where is the cause?"])
    D -->|"Recipe"| E["Correct FILES, RDEPENDS,<br/>or do_install"]
    D -->|"Upstream build system"| F["Patch it, and send<br/>the patch upstream"]
    C -->|"No, prebuilt"| G(["Can the vendor fix it?"])
    G -->|"Yes, soon"| H["Ask for a new delivery"]
    G -->|"No, or later"| I(["Is the risk known<br/>and accepted?"])
    I -->|No| J["Do not ship the file"]
    I -->|Yes| K["INSANE_SKIP for this package,<br/>with a reason and a review date"]
```

*Figure D29.1. Triage of a QA failure.*

## 29.2 `buildhistory` and output comparison between builds

A package update can drop a file, add a dependency, or double the size of an image without any QA error. The `buildhistory` class records the facts about each output in a Git repository, so that you can compare them:

```bitbake
# conf/local.conf, or the configuration of the CI
INHERIT += "buildhistory"
BUILDHISTORY_COMMIT = "1"
```

Each build adds a commit to `buildhistory/` in the build directory:

| Path | Content |
|---|---|
| `packages/<arch>/<recipe>/<package>/latest` | Version, size, dependencies, and file list |
| `images/<machine>/<libc>/<image>/installed-packages.txt` | Packages of the image |
| `images/.../installed-package-sizes.txt` | The same, sorted by size |
| `images/.../files-in-image.txt` | Every file with its mode, owner, and size |
| `images/.../depends.dot` | Graph of the runtime dependencies |
| `images/.../build-id.txt` | Configuration and revisions of the layers |

`buildhistory-diff` reports only what usually matters: changes to dependencies and file lists, and changes of size above ten percent:

```bash
# In the build directory: the last build against the one before
buildhistory-diff

# Between two revisions of the history repository, all changes
buildhistory-diff -a build-minus-3 HEAD
```

The class moves the tags `build-minus-1` to `build-minus-3` after each build. For longer distances, tag the repository yourself, for example with the pipeline number.

Three uses justify the small cost:

- **Review.** Attach the difference to each merge request that updates a recipe or a layer. The reviewer sees the effect on the image and not only the metadata.
- **Size budget.** Plot `IMAGESIZE` from `image-info.txt` over time, and fail the job when it passes a limit.
- **Protection of package feeds.** The `version-going-backwards` check compares the new version of a package with the recorded one. It works only when the history is present, so CI must keep the repository between builds. Set `BUILDHISTORY_PUSH_REPO` to push it after each build.

`buildhistory` does not enter the signatures of the tasks. You can enable it at any time without a rebuild. For recipes restored from shared state, it still records the packages, because the setscene variants of the tasks call it too.

## 29.3 Reproducible builds: `SOURCE_DATE_EPOCH`, path remapping, and `diffoscope`

A build is reproducible when the same sources and configuration give the same bytes, at another time, in another directory, and on another machine. This has practical value for a product team:

- You can prove which sources a binary comes from.
- Updates by delta stay small, because unchanged packages stay identical.
- Hash equivalence works: it depends on identical outputs ([Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#94-hash-equivalence-bb_hashserve-output-hashes-and-early-cutoff)).

The usual causes of differences, and the answer of OE-Core:

| Cause | Answer |
|---|---|
| Date and time in the output (`__DATE__`, archives, documents) | `SOURCE_DATE_EPOCH`, honored by compilers and many tools |
| Path of the build directory in debug information and `__FILE__` | `-ffile-prefix-map` options in `DEBUG_PREFIX_MAP` |
| User, host name, or kernel version of the builder | Fixed values in recipes, `pseudo` for file owners |
| Order of files in a directory, order of a hash table | Patches that sort, tools with `--sort` options |
| Libraries of the host found by `configure` | Sysroots for each recipe, and a filtered `PATH` |

`SOURCE_DATE_EPOCH` is computed for each recipe after `do_unpack`. The value is the date of the last commit for Git sources. For archives, it is the date of a known file such as `NEWS` or `ChangeLog`, and otherwise the date of the most recent file. When nothing is usable, a fixed fallback applies. A recipe with local files only has no meaningful date. Set the variable in the recipe if the output shows it:

```bitbake
# 2026-03-01 00:00:00 UTC, date of the release
SOURCE_DATE_EPOCH = "1772323200"
```

The path options come from `TARGET_CFLAGS`. A project that ignores `CFLAGS`, or that writes its own configuration into the binary (`configure` options, for example), brings the paths back. The `buildpaths` check catches this case.

### Check your own recipes

`oe-selftest` contains a test that builds twice, in two directories, one of them with no shared state, and compares all the packages. Restrict it to your recipes:

```bitbake
# conf/local.conf
OEQA_REPRODUCIBLE_TEST_LEAF_TARGETS = "training-hello"
OEQA_REPRODUCIBLE_TEST_PACKAGE = "package_ipk"
```

```bash
# In the build directory: keep the packages that differ, with a report
export OEQA_DEBUGGING_SAVED_OUTPUT=$PWD/repro
oe-selftest -r reproducible.ReproducibleTests.test_reproducible_builds
```

`LEAF_TARGETS` means that the dependencies come from shared state, and only the recipe itself is built from its sources. Without it, the test rebuilds the toolchain and everything else.

When packages differ, the test runs `diffoscope`, which unpacks archives, images, and ELF files recursively, and shows the first real difference instead of two different hashes. You can use it alone:

```bash
# In a directory with two versions of a package; install diffoscope on the host
diffoscope --html report.html a/training-hello_1.0-r0_cortexa57.ipk b/training-hello_1.0-r0_cortexa57.ipk
```

Read the report from the inside out. A difference in one string of one object file changes the build ID of the binary, the link to the debug file, the checksums of the package, and the image. Correct the innermost cause, and the others disappear.

## 29.4 `buildstats` analysis

The `buildstats` class is active by default. For each task it writes a small file with the elapsed time, the CPU time, the I/O counters, and the status:

```text
tmp/buildstats/20261228101500/training-hello-1.0-r0/do_compile
```

```bash
# In the build directory: tasks of the last build, longest first
buildstats-summary --sort duration --shortest 30

# What got slower since the reference build?
buildstats-diff --diff-attr walltime tmp/buildstats/20261220080000 tmp/buildstats/20261228101500
```

`buildstats-diff` compares CPU time by default, which is the right choice to find a real change in the work. Wall time also measures the load of the machine. Compare builds that ran the same tasks: with a different number of sstate hits, the totals say nothing.

`pybootchartgui` draws the tasks of a build on a time axis, with the CPU and disk load above them:

```bash
# In openembedded-core/scripts/pybootchartgui
./pybootchartgui.py -f svg -o /tmp/build /path/to/build/tmp/buildstats/20261228101500
```

The chart answers questions that a table cannot:

- Long periods with **one** running task show the critical path. A faster machine with more cores does not help there.
- A high I/O wait with idle cores shows that the storage is the limit.
- A large task that starts late, such as the build of a web browser engine, waits for a dependency. Look at this dependency first.

To find out why a task **ran** at all, use signatures and not statistics ([Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#97-diagnosis-of-unexpected-rebuilds-with-bitbake-diffsigs-bitbake-dumpsig-and--s-printdiff)). [Chapter 38](../part-09-production-maintenance/38-performance.md) covers the tuning of the build host.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| A QA warning appears in CI and not on a developer's machine | The task ran in CI, and came from shared state locally: the message is printed only when the task runs | Make the check an error, so that no object is created |
| `INSANE_SKIP` has no effect | Wrong package name in the override, or the check runs in another task without package scope | Read the task name in the message, and check the name of the package |
| `buildhistory-diff` shows no change after an update | The build restored nothing new, or `BUILDHISTORY_COMMIT` is `0` | Look at `git log` in `buildhistory/` |
| The reproducibility test passes, but two sites get different images | Different layer revisions or configuration | Compare `build-id.txt` of both builds |
| The same recipe differs in one build out of several | Race in a parallel build, or a directory listing without sorting | Repeat with `PARALLEL_MAKE = ""`, then compare with `diffoscope` |

## Summary

- `ERROR_QA` fails, `WARN_QA` warns, and `INSANE_SKIP` makes an exception for one package. Each exception needs a reason and a review date.
- Be stricter in your own layers with the `layer-<collection>` override.
- `buildhistory` shows the effect of a change on packages and images. Keep the repository between CI builds.
- Reproducibility supports provenance, small updates, and hash equivalence. OE-Core provides the means and a test.
- `buildstats` shows where the time goes. Compare CPU time between builds with the same tasks.

This chapter has no lab of its own. [Lab 14](../../labs/lab-14-ci-cache/README.md) uses the statistics of the shared cache.

## Review questions

1. A recipe fails with `[installed-vs-shipped]`. Why is `INSANE_SKIP` the wrong answer, and which two corrections are possible?
2. How do you make one check an error for your recipes without affecting those of a vendor layer?
3. Which kinds of regression does `buildhistory` reveal that QA checks do not?
4. Name two properties of OE-Core that a non-reproducible recipe weakens.
5. A recipe with local files prints its build date. Which date does it show, and how do you control it?
6. A build takes 40 minutes on 16 cores and 38 minutes on 32 cores. Which tool do you use, and what do you expect to see?
