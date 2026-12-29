# Chapter 12. Classes and build system integration

A class holds what several recipes would otherwise copy: the way to call a build tool, to install a service, or to split packages. Choosing the right one is most of the work of a new recipe, and writing a small one is often the best cleanup of an old layer.

## Objectives

After this chapter, you can:

- Pick the class that matches a build system, and find the variable that carries your options.
- Integrate services, users, and command alternatives without writing package scripts.
- Package prebuilt vendor binaries, and justify each QA exception.
- Write a class with a clear interface in the right directory.

## 12.1 `base`, `autotools`, `cmake`, `meson`, `pkgconfig`, and `kernel-module-split`

Every recipe inherits `base`. It defines the standard tasks, and it inherits the classes for patches, sysroots, and mirrors. The others are your choice:

| Class | For | Your options go in | `B` |
|---|---|---|---|
| none | Plain makefiles | `EXTRA_OEMAKE` | `${S}` |
| `autotools` | `configure.ac` | `EXTRA_OECONF` | `${WORKDIR}/build` |
| `autotools-brokensep` | Autotools that cannot build outside the sources | `EXTRA_OECONF` | `${S}` |
| `cmake` | `CMakeLists.txt` | `EXTRA_OECMAKE` | `${WORKDIR}/build` |
| `meson` | `meson.build` | `EXTRA_OEMESON` | `${WORKDIR}/build` |

What these classes do for you is mainly cross-compilation. `cmake` writes a toolchain file (`toolchain.cmake`) with the compiler, the flags, and the search paths restricted to the sysroots. `meson` writes a cross file and a native file. `autotools` runs `autoreconf`, passes `--build` and `--host`, and gives cached answers for tests that would need to run a target program.

A typical recipe is then short:

```bitbake
inherit cmake pkgconfig

EXTRA_OECMAKE = "-DBUILD_TESTING=OFF"

PACKAGECONFIG ??= ""
PACKAGECONFIG[ssl] = "-DWITH_SSL=ON,-DWITH_SSL=OFF,openssl"
```

`pkgconfig` is easy to forget. It adds the native `pkg-config` program and points it at the target sysroot. Without it, a configure script finds no library, or finds nothing silently. Inherit it as soon as the sources mention `pkg-config`, `pkg_check_modules`, or `dependency()`.

`kernel-module-split` belongs to another family. The `kernel` and `module` classes inherit it to create one package for each kernel module, and to handle `KERNEL_MODULE_AUTOLOAD`. You rarely inherit it yourself: use `module` for an external module ([Chapter 24](../part-05-bsp-boot/24-linux-kernel.md)).

```mermaid
classDiagram
    direction LR
    class base {
        do_fetch ... do_build
    }
    class siteinfo {
        cached configure results
    }
    class autotools {
        EXTRA_OECONF
    }
    class cmake {
        EXTRA_OECMAKE
    }
    class meson_routines["meson-routines"]
    class meson {
        EXTRA_OEMESON
    }
    class python_pep517 {
        builds a wheel
    }
    class setuptools3
    class kernel_module_split["kernel-module-split"]
    class kernel
    class module
    class deploy {
        DEPLOYDIR
    }
    base <|-- autotools
    base <|-- cmake
    base <|-- meson
    base <|-- python_pep517
    base <|-- kernel
    base <|-- module
    siteinfo <|-- autotools
    siteinfo <|-- meson_routines
    meson_routines <|-- meson
    python_pep517 <|-- setuptools3
    kernel_module_split <|-- kernel
    kernel_module_split <|-- module
    deploy <|-- kernel
```

*Figure D12.1. Inheritance of common classes.*

The arrows to `base` are implicit: BitBake adds it to every recipe. The other arrows are `inherit` lines in the classes.

## 12.2 `systemd`, `useradd`, `update-alternatives`, and `update-rc.d`

These classes add no build step. They write package scripts from a few variables, so you do not write them by hand.

**`systemd`** enables units when the package is installed. The recipe installs the unit file itself:

```bitbake
inherit systemd

SRC_URI += "file://acme-agent.service"
SYSTEMD_SERVICE:${PN} = "acme-agent.service"
# SYSTEMD_AUTO_ENABLE:${PN} = "disable"

do_install:append() {
    install -D -m 0644 ${UNPACKDIR}/acme-agent.service \
        ${D}${systemd_system_unitdir}/acme-agent.service
}
```

The class adds the unit files to `FILES`, and it stops the build if a unit in `SYSTEMD_SERVICE` was not installed. `SYSTEMD_PACKAGES` is `${PN}` by default. Set it when the unit belongs to another package. Without `systemd` in `DISTRO_FEATURES`, the class does nothing.

**`useradd`** creates system users and groups. The user must exist when the recipe runs `chown` in `do_install`, so the class creates it in the recipe sysroot, and again in the image:

```bitbake
inherit useradd

USERADD_PACKAGES = "${PN}"
GROUPADD_PARAM:${PN} = "--system acme"
USERADD_PARAM:${PN} = "--system --gid acme --no-create-home --shell /sbin/nologin acme"

do_install:append() {
    install -d -o acme -g acme -m 0750 ${D}${localstatedir}/lib/acme
}
```

IDs are allocated when the image is built, and they can change when the list of packages changes. This is a problem for a data partition that survives updates. Use the `useradd-staticids` extension (`USERADDEXTENSION`) with fixed tables in that case.

**`update-alternatives`** lets several packages provide the same command. BusyBox and `coreutils` both have `ls`. Each package installs its program under a private name, and a link points to the one with the highest priority:

```bitbake
inherit update-alternatives

ALTERNATIVE:${PN} = "logger"
ALTERNATIVE_LINK_NAME[logger] = "${bindir}/logger"
ALTERNATIVE_PRIORITY = "100"
```

If the installed file has the same path as the link, the class renames it to `logger.${BPN}`. Install the program normally, and let the class do it.

**`update-rc.d`** is the equivalent of `systemd` for SysVinit: `INITSCRIPT_NAME` and `INITSCRIPT_PARAMS`. A recipe that supports both init managers inherits both classes. When the distro has `systemd`, the `systemd` class tells the other to do nothing.

## 12.3 `allarch`, `nopackages`, `deploy`, and `bin_package`

| Class | Use it when | Effect |
|---|---|---|
| `allarch` | The output does not depend on the architecture: scripts, fonts, configuration | One package for all machines (`PACKAGE_ARCH = "all"`). No compiler flags in the signature |
| `nopackages` | The recipe produces nothing to install on a target | Removes the packaging tasks |
| `deploy` | The recipe produces files for the boot chain or for flashing | `DEPLOYDIR` and shared state for `do_deploy` |
| `bin_package` | The sources are already an installed tree | No configure or compile. `do_install` copies `S` to `D` |

`allarch` has a condition: no dependency may change with the architecture. A script package that depends on a machine-specific package gets a different signature for each machine, and the machines overwrite each other's `all` package. `oe-selftest` and `yocto-check-layer` detect this.

A firmware recipe often combines two of them:

```bitbake
inherit deploy nopackages
```

## 12.4 Prebuilt vendor binaries: stripping, sonames, and QA exceptions

Vendor binaries arrive without sources and without respect for your conventions. Each problem has a precise answer:

| Problem | Message or symptom | Answer |
|---|---|---|
| The binary is already stripped | `already-stripped` | `INSANE_SKIP:${PN} += "already-stripped"` |
| Stripping breaks the file (signature, packed data) | Fails on the target only | `INHIBIT_PACKAGE_STRIP = "1"` |
| It was not linked with your flags | `ldflags` | `INSANE_SKIP:${PN} += "ldflags"` |
| The library has no version, `libfoo.so` | Goes to `-dev`, then `dev-elf` | `FILES_SOLIBSDEV = ""` and `FILES:${PN} += "${libdir}/libfoo.so"` |
| It needs a library that nobody provides | `file-rdeps` | Find the provider. Skip only if the library is loaded optionally |
| It bundles its own copy of a common library | Other packages depend on this recipe | `PRIVATE_LIBS = "libssl.so.3"` |
| It exists for one architecture only | Fails on other machines | `COMPATIBLE_HOST = "aarch64.*-linux"` |

A complete recipe:

```bitbake
SUMMARY = "Vendor speech codec, binary release"
LICENSE = "LicenseRef-Vendor-Codec"
LIC_FILES_CHKSUM = "file://EULA.txt;md5=..."
LICENSE_FLAGS = "commercial_${BPN}"

SRC_URI = "https://vendor.example.com/${BP}-aarch64.tar.gz"
SRC_URI[sha256sum] = "..."
S = "${UNPACKDIR}/${BP}-aarch64"

COMPATIBLE_HOST = "aarch64.*-linux"

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install() {
    install -D -m 0755 ${S}/lib/libcodec.so ${D}${libdir}/libcodec.so
    install -D -m 0644 ${S}/include/codec.h ${D}${includedir}/codec.h
}

# The vendor library has no soname, and the vendor strips it.
FILES_SOLIBSDEV = ""
FILES:${PN} += "${libdir}/libcodec.so"
INSANE_SKIP:${PN} += "already-stripped ldflags"
```

`${BPN}` in `LICENSE_FLAGS` forces each product to accept this license by name, in `LICENSE_FLAGS_ACCEPTED`.

> **Warning:** Limit an `INSANE_SKIP` to one package and one test, and write the reason in a comment. Removing a test from `ERROR_QA` hides the same problem in every other recipe.

Do not skip `file-rdeps` or `arch` to get past an error. The first says that the program will not start for lack of a library. The second says that it is for another processor.

A binary with a soname deserves a second look. If it is linked to `libssl.so.1.1` and your release has `libssl.so.3`, no QA exception helps. Ask the vendor for a new build, or package the old library and accept its maintenance.

## 12.5 Writing a class: `classes/`, `classes-recipe/`, and `classes-global/`

The directory states how the class may be used:

| Directory | Used with | Examples |
|---|---|---|
| `classes-recipe/` | `inherit` in a recipe | `cmake`, `systemd`, `deploy` |
| `classes-global/` | `INHERIT` in a configuration file | `package`, `insane`, `sstate` |
| `classes/` | Either | `buildhistory`, `useradd`, `externalsrc` |

`inherit` searches `classes-recipe/`, then `classes/`. `INHERIT` searches `classes-global/`, then `classes/`. A class in the wrong directory is simply not found. Put new classes in `classes-recipe/` unless you have a reason not to.

Lab 6 writes this class. It turns a program into a `systemd` service:

```bitbake
# classes-recipe/training-service.bbclass (extract)
inherit systemd features_check

REQUIRED_DISTRO_FEATURES += "systemd"

# Interface: defaults that a recipe can replace
TRAINING_SERVICE_EXEC ??= "${bindir}/${BPN}"
TRAINING_SERVICE_RESTART ??= "on-failure"

SYSTEMD_SERVICE:${PN} = "${BPN}.service"

python () {
    # Check the interface at parse time, not on the target.
    if not d.getVar("TRAINING_SERVICE_EXEC").startswith("/"):
        raise bb.parse.SkipRecipe("TRAINING_SERVICE_EXEC must be an absolute path")
}

do_install:append() {
    install -D -m 0644 ${TRAINING_SERVICE_DIR}/${BPN}.service \
        ${D}${systemd_system_unitdir}/${BPN}.service
}
```

It shows the decisions that every class needs:

- **Prefix the variables of the interface**, so that they collide with nothing, and document them at the top of the file.
- **Give weak defaults with `??=`.** The recipe can then use `=` before or after the `inherit` line. A class that uses `=` overwrites what the recipe set earlier.
- **Choose how to extend a task.** `do_install:append()` in the class always runs, whether the recipe defines `do_install` or not. It suits a class that *adds* something. `EXPORT_FUNCTIONS do_install` provides a *default* that the recipe can replace, and still call as `classname_do_install`. It suits a class for a build system.
- **Fail early.** An anonymous Python function runs at parse time. `SkipRecipe` makes only this recipe unavailable, with your message. `bb.fatal` stops the parsing of the whole build.
- **Keep the parser fast.** An anonymous function runs for each recipe that inherits the class. Do not read large files or start programs there.

Names with a hyphen work for `inherit`, but not with `EXPORT_FUNCTIONS`, because the function name must be valid in a shell. The build class names in OE-Core use an underscore for that reason.

`inherit_defer` evaluates the class name at the end of parsing. Use it when the name depends on a variable that an append file may still change:

```bitbake
inherit_defer ${@bb.utils.contains('PACKAGECONFIG', 'python', 'setuptools3-base', '', d)}
```

When is a class not the answer? If two versions of one recipe share code, use an include file (`require boardinfo.inc`). If one recipe needs three extra lines, write the three lines. Two recipes with the same twenty lines are a good reason for a class.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Could not inherit file classes/x.bbclass` | Wrong directory, or the layer is missing | Check `classes-recipe/`, and `bitbake-layers show-layers` |
| CMake or Meson does not find an installed library | `pkgconfig` not inherited, or a missing `DEPENDS` | Add both, and read `log.do_configure` |
| `Didn't find service unit '...', specified in SYSTEMD_SERVICE` | The unit is not installed, or the name differs | Compare with `${D}${systemd_system_unitdir}` |
| The `useradd` class stops with "doesn't set USERADD_PACKAGES" | Missing variable | Set it, usually to `${PN}` |
| A variable of the recipe has no effect | The class assigns it with `=` after your line | Move the assignment after `inherit`, and fix the class |
| `dev-elf` or `dev-so` QA error | Unversioned library, or a library in the wrong package | Set `FILES_SOLIBSDEV`, or fix `FILES` |

## Summary

- The build system decides the class. The class carries the cross-compilation settings, and one variable carries your options.
- `systemd`, `useradd`, and `update-alternatives` generate package scripts from variables.
- A prebuilt binary needs precise, commented exceptions, never a global one.
- A class needs a prefix, weak defaults, parse-time checks, and the right directory.

Practice with [Lab 6](../../labs/lab-06-reusable-class/README.md).

## Review questions

1. A CMake project does not find `libcurl`, although `DEPENDS` contains `curl`. What do you check first?
2. A class must install one extra file in every recipe that inherits it. Do you use `EXPORT_FUNCTIONS` or `do_install:append()`? Why?
3. A vendor delivers `libfoo.so` with no version. Without special care, which package receives it, and what happens in the image?
4. Why does the `useradd` class create the user twice?
5. You put `acme-service.bbclass` in `classes-global/`, and recipes fail to inherit it. Explain.
6. What is the difference between `bb.fatal()` and `bb.parse.SkipRecipe` in an anonymous function of a class?
