# Appendix G. Answers: Part III

Answers to the review questions of [Part III](../part-03-recipes-packaging/00-introduction.md).

## Chapter 10

1. Name it `name_2.0~rc1.bb`. The tilde sorts before the empty string, so `2.0` is newer than `2.0~rc1`. With `2.0rc1`, the package manager considers the release candidate newer, and devices that update from a feed never install the final version.
2. Put the special file in `files/<machine>/app.conf` and keep the common one in `files/app.conf`: `FILESPATH` selects the right one. The package must then be specific to the machine. BitBake sets `PACKAGE_ARCH` itself when the directory has the exact name of `MACHINE`. For a machine family or another override, set `PACKAGE_ARCH = "${MACHINE_ARCH}"` yourself.
3. The common license file is part of OE-Core and never changes with the sources. A new license in the next upstream version would go unnoticed.
4. Set `DEPENDS = "curl"` for the headers and the library, and `RDEPENDS:${PN} = "tar"` for the program. Leave out the runtime dependency on the `libcurl` package: `do_package` finds it in the ELF file.
5. When the feature is disabled, nothing is passed to the build system. A configure script that detects libraries can enable the feature by itself, depending on what is in the sysroot, and without the matching dependencies.
6. Remove the assignment. The Git fetcher unpacks to `${UNPACKDIR}/${BP}`, which is the default value of `S`. On 6.0, the old value stops the build with an error.

## Chapter 11

1. An assignment in a makefile has priority over the environment, so `make` uses `gcc` of the host. A variable on the command line of `make` has priority over the makefile. `EXTRA_OEMAKE` carries it: `'CC=${CC}'`.
2. A adds the directory to `SYSROOT_DIRS`, for example `SYSROOT_DIRS += "${sysconfdir}/a"`. B adds A to `DEPENDS` and reads the file in `${STAGING_ETCDIR_NATIVE}` or, for the target file, `${STAGING_DIR_HOST}${sysconfdir}/a`. In `/usr/share/a/`, A has nothing to do, because `${datadir}` is in `SYSROOT_DIRS` by default.
3. All tasks up to `do_populate_sysroot`. `do_package` is not one of them: it runs in parallel. The packaging of the program, however, waits for `do_packagedata` of the library.
4. No task depends on `do_checkstyle`, because the line has no `before`. It is right for a task that people call with `bitbake -c checkstyle recipe`. For a check in every build, add `before do_compile` or `before do_build`.
5. The schema file is not a declared input, so it is not in the signature. List it in `SRC_URI`, or in `do_x[file-checksums]`. With `[nostamp]`, the task and everything after it run in every build.

## Chapter 12

1. Check that the recipe inherits `pkgconfig`. Without it, `pkg_check_modules` does not look in the target sysroot. Then read `log.do_configure`.
2. `do_install:append()`. It adds to whatever the recipe defines. A function exported with `EXPORT_FUNCTIONS` is only a default: a recipe with its own `do_install` replaces it, and the extra file disappears.
3. The pattern for unversioned `lib*.so` files belongs to `${PN}-dev`, so the library goes there, and the `dev-elf` QA check reports it. If the check is skipped, the image does not contain the library, and the program fails to start. Set `FILES_SOLIBSDEV = ""` and add the file to `FILES:${PN}`.
4. The first time, in the recipe sysroot, so that `chown` in `do_install` can find the name. The second time, in the root file system, through the `preinst` script of the package.
5. `inherit` in a recipe searches `classes-recipe/` and `classes/` only. `classes-global/` is for classes named in `INHERIT`, in the configuration.
6. `SkipRecipe` makes this recipe unavailable, with a reason that BitBake prints if somebody asks for it. `bb.fatal()` stops the parsing, so nobody can build anything.

## Chapter 13

1. `+=` puts the new package after `${PN}`, whose pattern `${bindir}/*` has already taken the file. The new package is empty and is not written. Use `PACKAGE_BEFORE_PN = "${PN}-cli"`.
2. If the driver is built into the kernel, the module package does not exist. `RRECOMMENDS` skips it, while `RDEPENDS` makes the installation fail.
3. The script runs on the build host with `$D` set, where no `systemd` manages the target. The script fails, and the image build stops, or it affects the host. Run the command only when `$D` is empty, or let the `systemd` class do it.
4. Move the work to build time, for example by generating the data in `do_install` or in a script that uses `$D`. Or move it to a service that writes to a data partition at the first start.
5. The version of the package did not increase. A PR server adds a number to the revision each time the package changes.
6. Change one byte of the index, or sign it with another key, and publish it to a test feed. The device must refuse it. With `opkg`, this requires `check_signature`, which is commented out in the default configuration.

## Chapter 14

1. Build: `x86_64-linux`, the build host. Host: `x86_64-oesdk-linux`, the machine of the developer. Target: `aarch64-oe-linux`, the device.
2. Another recipe in `DEPENDS` itself depends on `zlib`, so the header is in the sysroot. When that recipe stops using `zlib`, your build breaks without any change on your side.
3. The C library needs the support functions of the compiler to be built and linked. `libgcc-initial` provides a minimal version that does not need a C library. The final `libgcc` is built afterwards, with the features that need one.
4. Both boards produce a package with the same name, version, and architecture `cortexa53`, but with different content. The last build wins, and shared state keeps changing between the two. Set `PACKAGE_ARCH = "${MACHINE_ARCH}"`, preferably in a small recipe that holds only the configuration.
5. The C library: a binary for glibc does not run with musl. `readelf -d` shows the libraries that it needs, and `readelf -V` shows the glibc symbol versions, which also give the minimum version.

## Chapter 15

1. In `meta-acme`, `recipes-connectivity/openssl/openssl_%.bbappend` or a similar name, and a directory next to it with one patch file for each commit. The recipe in OE-Core is not changed.
2. `update-recipe` writes the patches and keeps the recipe in the workspace. `finish` writes them to the layer that you name, and then removes the recipe from the workspace.
3. A patch that fails stops the build, and somebody looks at it. A patch with fuzz is applied at a place that only looks similar, and the build can succeed with wrong code.
4. The reason is not valid: error handling is useful to every user. Ask the author to send the patch upstream and to use `Submitted` with a link. `Inappropriate` is for changes that make sense only in your environment.
5. The patch was written for a precise version. The error forces somebody to check whether it is still needed and still correct, instead of applying it to code that it was not written for.
6. A Git fork with a recipe that points to it, and a plan to send changes upstream. The risks: nobody rebases the fork, and the layer no longer shows what differs from upstream, which also misleads CVE tools.

## Chapter 16

1. `python_poetry_core`. With `setuptools3`, the `do_check_backend` task reports a wrong back end, and the build fails when there is no `setup.py`.
2. BitBake must download the crates in `do_fetch`, verify them, and put them in the source mirror, before Cargo runs without a network. BitBake does not read `Cargo.lock`, which is inside sources that are not fetched yet when the recipe is parsed.
3. For the crate, you update four lock files, generate four lists again, and rebuild four programs. Upstream may also need to accept a new version. For the shared library, you patch or upgrade one recipe, and all the programs use it.
4. Only in the job that builds the interface, or on the workstation. The recipe installs the static files that this job produced. The device has no Node.js.
5. The build fails without access to the Internet. The modules are not in `DL_DIR` or in the source mirror, so you cannot rebuild the release later. The SBOM and the license data do not contain them.
