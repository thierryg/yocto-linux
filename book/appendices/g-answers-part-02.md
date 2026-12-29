# Appendix G.2. Answers to the review questions of Part II

## Chapter 5

1. The value is ` wic`: `+=` does not see the weak default and creates a normal value, which hides `ext4`. Use `IMAGE_FSTYPES:append = " wic"`, which acts on the weak default when the variable is read.
2. `A:append:board` adds `x` to `A` when `board` is active. `A:board:append` adds `x` to the separate value `A:board`, and this result then replaces `A` completely. If nobody set `A:board`, the base value is lost.
3. No assignment can do it, because `:remove` runs last, even on a value from an override. The clean solution is to change the distro, or to use another distro configuration without this line. Python code in an append file can call `d.setVar()`, which drops the recorded operations, but it hides the intention.
4. `THISDIR` is the folder of the file that BitBake is reading at that moment. `:=` stores the folder of the append file. With a lazy value, `THISDIR` would be expanded later, when it no longer points to the append file.
5. It runs at the end of the parse of each recipe and of each variant, after the append files, the deferred classes, and the expansion of the variable names. It sees the final values, except for the changes that later anonymous functions make.
6. `after` only orders the task when it is part of the build. No other task depends on it, so BitBake leaves it out. Add `before`, for example `before do_build`, or call it with `bitbake -c sign`.

## Chapter 6

1. The distro wins, because `bitbake.conf` includes it after `local.conf`, and the last `=` counts. With `?=`, the distro finds that `A` already has a value and keeps `1`.
2. Only this variable, with its flags. The recipe's datastore is a copy-on-write layer over the configuration, and a write copies one variable from the parent into this layer.
3. `A` has the value of `A:aarch64`. BitBake reads `OVERRIDES` from left to right and keeps the last name that matches. `qemuarm64` is stronger, but no value exists for it.
4. `PARALLEL_MAKE` is in `BB_HASHCONFIG_IGNORE_VARS`, so the configuration hash and the cache stay valid. `DISTRO_FEATURES` changes the hash, and BitBake parses all recipes.
5. The override `pn-zlib` compares the final `PN`, and the native variant has `PN = "zlib-native"`. Use `EXTRA_OECONF:pn-zlib-native`.

## Chapter 7

1. BitBake builds 1.2, because layer A has the higher priority, and the version number counts only inside one layer. Set `PREFERRED_VERSION_foo = "2.0"` to select the other recipe.
2. A task dependency is missing. `DEPENDS` acts through `do_prepare_recipe_sysroot`, which runs after `do_fetch`, and it names the target recipe `bar`. Add `do_fetch[depends] += "bar-native:do_populate_sysroot"`.
3. `[rdeptask]` waits for the recipes that provide the direct runtime dependencies. `[recrdeptask]` also includes the direct build dependencies, and then continues through the links between tasks to every recipe that they reach.
4. BitBake filters the environment of the user, and `CFLAGS` is not in the list of variables that pass. Set the value in the metadata, or name the variable in `BB_ENV_PASSTHROUGH_ADDITIONS` if it must come from outside.
5. The download then escapes the checksums, the mirrors, and the license data, and the result can change from day to day. Declare the files in `SRC_URI`, so that `do_fetch` gets them.
6. Look at the critical path: a chain of dependent tasks does not use more cores. Compare it with the total build time, then shorten its largest tasks, or avoid them with shared state. Also check that the disk or the memory is not the limit.

## Chapter 8

1. The new value only describes what you received, which can be an error page or a modified archive. Look at the renamed file, and compare the checksum with the one that the project publishes.
2. BitBake tries `PREMIRRORS` before the original URL, and `MIRRORS` after a failure. Both can replace an upstream site that disappears, but only a mirror that you control and fill guarantees it. That is usually the one in `PREMIRRORS`.
3. A tag can move, and BitBake must contact the server in each parse to resolve it. A commit hash names the content exactly and works offline. `tag=` adds a check that the tag and the commit still agree.
4. In the recipe and its Git history, the task logs, the output of `bitbake -e`, the signature files, the buildhistory, and the SBOM.
5. Set `BB_FETCH_PREMIRRORONLY = "1"` and an empty `DL_DIR`, then run `bitbake --runall=fetch` for the image. If it passes, every source came from the mirror.
6. `externalsrc`, often through `devtool modify`. The build prints "compiling from external source tree". Search the configuration and the `devtool` workspace for `EXTERNALSRC`.

## Chapter 9

1. The first task with a new signature runs, which is `do_fetch` for a `file://` source, and then the later tasks of the library. The libraries are identical, so `do_populate_sysroot` keeps its unified hash, and no dependent compiles again. The `-src` package contains the changed C file, so the output of `do_package` differs, and the dependents run their packaging and SPDX tasks again.
2. The task does not run again when the value changes. The binary keeps the old value, and shared state gives it to other builds, without any error.
3. First, the runner may not use the team's hash equivalence server, so it looks for objects under the wrong names. Second, a variable of the CI system may enter the signatures, or `uninative` may be disabled, which affects only the `-native` recipes. `bitbake-diffsigs` tells them apart: different signatures point to a variable, and equal signatures with missing objects point to the mirror or the server.
4. Its result is not needed by other recipes. They use only what `do_populate_sysroot`, `do_package`, and similar tasks store. When these objects exist, `do_compile` is not necessary, and a build tree would be large and difficult to relocate.
5. It changes the path of the dynamic loader in each native program, so that all of them use the C library that OE-Core supplies. When its glibc is older than the one on the host, a program built on this host can need missing symbols. OE-Core therefore disables `uninative` with a warning, and native objects are no longer shared between distributions.
