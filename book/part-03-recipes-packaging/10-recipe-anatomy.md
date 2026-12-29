# Chapter 10. Recipe anatomy

A recipe is a set of variables and a few functions. Most of its behavior comes from defaults in `bitbake.conf` and `base.bbclass`, so a good recipe states only what differs from them.

## Objectives

After this chapter, you can:

- Name and version a recipe so that upgrades sort correctly.
- Write the mandatory metadata, and explain what each variable protects you from.
- Place sources, build output, and local files with `S`, `B`, `UNPACKDIR`, and `FILESPATH`.
- Express build and runtime dependencies, and make features optional with `PACKAGECONFIG`.

## 10.1 Naming and versioning: `PN`, `PV`, `PR`, `PE`, and Git-based versions

BitBake reads the name and the version from the file name. `boardinfo_1.0.bb` gives `PN = "boardinfo"` and `PV = "1.0"`. The underscore is the separator, so a version cannot contain one.

| Variable | Meaning | Who sets it |
|---|---|---|
| `PN` | Recipe name, including variants such as `-native` or `lib32-` | File name |
| `BPN` | `PN` without the variant prefix or suffix | Derived |
| `PV` | Upstream version | File name, or the recipe for Git revisions |
| `PR` | Revision of the recipe for one `PV`, `r0` by default | The PR server, in practice |
| `PE` | Epoch, empty by default | The recipe, when versions go backward |

`BP` is `${BPN}-${PV}`. Use `BPN` and `BP` in `SRC_URI`, not `PN`: a `-native` variant must fetch the same archive. The `src-uri-bad` QA check rejects `${PN}` there.

A package manager compares versions in the order epoch, version, revision. Three cases need attention:

- **Pre-releases.** `1.5rc2` sorts after `1.5`. Write `1.5~rc2`, because the tilde sorts before the empty string.
- **A version that goes backward.** Upstream moves from `2024.1` to `1.0`. Set `PE = "1"`, and keep it forever: removing the epoch makes the version go backward again.
- **Metadata changes at a constant version.** A new patch does not change `PV`. A device that updates from a feed needs a higher revision. The PR server adds one (`EXTENDPRAUTO`) when `PRSERV_HOST` is set. Do not bump `PR` by hand.

For a Git revision that is not a release, put the last release and `+git` in `PV`:

```bitbake
# boardinfo_git.bb
PV = "1.0+git"
SRC_URI = "git://git.example.com/boardinfo.git;protocol=https;branch=main"
SRCREV = "3f1c0d9b6a5e4f7d8c9b0a1e2d3c4b5a69788796"
```

The `+` sign matters. When `PKGV` contains it, the packaging code appends a counter and the first ten digits of the revision, for example `1.0+git0+3f1c0d9b6a`. The counter comes from the PR server. Without a server it stays at 0, and package versions do not sort by commit date.

> **Warning:** `SRCREV = "${AUTOREV}"` asks the server for the latest commit at parse time. The same metadata then builds different code tomorrow. Keep it out of any branch that produces releases.

## 10.2 Mandatory metadata: `SUMMARY`, `LICENSE`, `LIC_FILES_CHKSUM`, and `SRC_URI`

```bitbake
SUMMARY = "Board identification tool"
DESCRIPTION = "Prints the board model, the kernel release, and a label."
HOMEPAGE = "https://www.example.com/boardinfo"
SECTION = "console/utils"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=6c81fb4d3ac75247714b74270e8989da"

SRC_URI = "https://www.example.com/releases/${BP}.tar.gz"
SRC_URI[sha256sum] = "b3c5..."
```

`LICENSE` is the only variable whose absence stops the parser: *This recipe does not have the LICENSE field set*. It uses SPDX identifiers, joined with `&` when all the licenses apply and with `|` when you can choose. A recipe that produces packages under different licenses overrides it for each package, as in `LICENSE:${PN}-doc = "GFDL-1.3-only"`.

> **Next release (6.1):** `LICENSE` takes SPDX expressions with `AND` and `OR`. The older operators are converted with a warning. See [Chapter 39](../part-09-production-maintenance/39-maintenance-migration.md) for migrations.

`LIC_FILES_CHKSUM` detects a license change during an upgrade. When the text changes, the `license-checksum` check fails, and somebody must read the new text before updating the value. If the license is in the header of a source file, checksum only those lines:

```bitbake
LIC_FILES_CHKSUM = "file://src/main.c;beginline=1;endline=22;md5=..."
```

Point it at a file in the sources. `${COMMON_LICENSE_DIR}/MIT` always has the same checksum, so it detects nothing. Use it only when upstream ships no license text.

`SRC_URI` lists what to fetch, and [Chapter 8](../part-02-bitbake-internals/08-fetchers.md) covers the fetchers. Every remote file needs a `sha256sum`. If it is missing, `do_fetch` fails and prints the line to add.

`SUMMARY` has a default value (`${PN} version ${PV}-${PR}`), so nothing fails without it. Write one anyway: it becomes the summary of every package.

## 10.3 `S`, `B`, and `UNPACKDIR` after the `WORKDIR` change

Four directories structure the work of a recipe:

| Variable | Default | Content |
|---|---|---|
| `WORKDIR` | `${TMPDIR}/work/<arch>/${PN}/${PV}` | Everything that belongs to the recipe |
| `UNPACKDIR` | `${WORKDIR}/sources` | What `do_unpack` extracts, emptied before each unpack |
| `S` | `${UNPACKDIR}/${BP}` | Top of the source tree, where patches apply |
| `B` | `${S}` | Build directory. `cmake` and `meson` set it to `${WORKDIR}/build` |

Older releases unpacked directly into `WORKDIR`, next to `temp/`, `image/`, and the sysroots. A file removed from `SRC_URI` stayed there and could still enter the build. With a separate directory, BitBake can delete and recreate it.

The consequences for a recipe:

- For a release archive that unpacks to `name-version/`, **do not set `S`**. The default is right.
- For a Git repository, do not set `S` either. The fetcher unpacks to `${BP}` by default (`BB_GIT_DEFAULT_DESTSUFFIX`).
- For an archive with another top directory, set `S = "${UNPACKDIR}/other-name"`.
- For a recipe with only local files, set `S = "${UNPACKDIR}"`.
- In tasks, read local files from `${UNPACKDIR}`, never from `${WORKDIR}`.

The checks are strict. `S = "${WORKDIR}"` and an `S` defined from `WORKDIR` stop with an error, and so does the old `S = "${WORKDIR}/git"`.

> **Legacy LTS (5.0):** Scarthgap has no `UNPACKDIR`: sources are unpacked to `WORKDIR`, `S` defaults to `${WORKDIR}/${BP}`, and Git sources go to `${WORKDIR}/git`. A layer that supports both releases needs `UNPACKDIR ??= "${WORKDIR}"` in its `layer.conf` and an explicit `S` in the recipes that use Git.

```mermaid
classDiagram
    class recipe["boardinfo_1.0.bb : Recipe"] {
        PN = boardinfo
        PV = 1.0
        PF = boardinfo-1.0-r0
        LICENSE = MIT
        PACKAGECONFIG = json
    }
    class dirs["work directories : Paths"] {
        WORKDIR = .../boardinfo/1.0
        UNPACKDIR = WORKDIR/sources
        S = UNPACKDIR/boardinfo-1.0
        B = S
        D = WORKDIR/image
    }
    class build["DEPENDS : Build dependencies"] {
        virtual/cross-cc
        virtual/libc
        pkgconf-native
        json-c
    }
    class pkg["boardinfo : Package"] {
        FILES = /usr/bin/*, /etc, ...
        RDEPENDS = glibc, json-c
        CONFFILES = /etc/boardinfo.conf
    }
    class src["SRC_URI : Sources"] {
        file://boardinfo-1.0.tar.gz
    }
    recipe *-- dirs : derived from PN and PV
    recipe *-- src : fetches
    recipe *-- build : base defaults, inherit, PACKAGECONFIG
    recipe *-- pkg : produces
    src ..> dirs : unpacked to UNPACKDIR
```

*Figure D10.1. One recipe and its resolved variables.*

The recipe in the figure is the one you write in Lab 5. It sets fewer than ten variables. Everything else in the figure is a default, a class, or a computed value, and `bitbake-getvar -r boardinfo S` shows where each one comes from.

## 10.4 Local files and the `FILESPATH` search order

A `file://` entry in `SRC_URI` names a file, not a path. BitBake looks for it in the directories of `FILESPATH`. For each recipe, `base.bbclass` starts from three directories next to the recipe:

1. `${BP}/`, for example `boardinfo-1.0/`
2. `${BPN}/`, for example `boardinfo/`
3. `files/`

It then combines each one with the entries of `FILESOVERRIDES`, from the most specific to the least: distro, machine and its families, architecture, and finally no override. The override wins over the directory: `files/qemuarm64/app.conf` is found before `boardinfo-1.0/app.conf`.

```text
recipes-support/boardinfo/
├── boardinfo_1.0.bb
└── files/
    ├── app.conf             # every other machine
    └── qemuarm64/
        └── app.conf         # used when MACHINE = "qemuarm64"
```

This gives one configuration file per machine without a line of code. The recipe output now depends on the machine. When the file comes from a directory with the exact name of `MACHINE`, BitBake notices it and sets `PACKAGE_ARCH` to `${MACHINE_ARCH}`. For a directory named after a machine **family** or after another override, it does not. Set `PACKAGE_ARCH = "${MACHINE_ARCH}"` yourself in that case, or two machines with the same tune overwrite each other's package.

An append file adds its own directory in front of the list:

```bitbake
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
```

Both details matter. The immediate assignment `:=` captures the directory of the append file, because `THISDIR` has another value later. The colon at the end separates the new entry from the previous ones. Without it, the last path is wrong and the file is not found.

When a file comes from the wrong place, print the search list and compare:

```bash
# In the build directory
bitbake-getvar --value -r boardinfo FILESPATH | tr ':' '\n' | head
```

## 10.5 Build and runtime dependencies

Two questions, two variables, two name spaces:

| | Build time | Run time |
|---|---|---|
| Variable | `DEPENDS` | `RDEPENDS:${PN}`, `RRECOMMENDS:${PN}` |
| Contains | Recipe names (`PROVIDES`) | Package names (`RPROVIDES`) |
| Effect | The sysroot of the other recipe is available before `do_configure` | The package manager installs the other package |
| Scope | The recipe | One package |

`DEPENDS` for the target always starts with the compiler, the C library, and the compiler runtime (`BASE_DEFAULT_DEPS`). Recipes that compile nothing remove them with `INHIBIT_DEFAULT_DEPS = "1"`.

Three rules avoid most mistakes:

- **A tool that runs on the build host is a `-native` dependency.** `DEPENDS = "protobuf"` gives you a `protoc` for the target that cannot run. You usually need both `protobuf` and `protobuf-native`.
- **Do not list shared libraries in `RDEPENDS`.** The packaging code finds them in the ELF files, with the right package name. See [Section 13.2](13-packaging.md#132-automatic-runtime-dependencies-shared-libraries-and-pkg-config).
- **Do list what no tool can see:** a program started with `system()`, a Python module, a kernel module, or a data file.

A missing `DEPENDS` does not always fail. The configure script may find that a library is absent and disable a feature silently. Sysroots that belong to one recipe make the result stable, but not correct. Read `log.do_configure` once for each new recipe, and look for "not found".

> **Warning:** `RDEPENDS = "bash"` without a package name has no effect on any package. Always write the override: `RDEPENDS:${PN}`.

## 10.6 `PACKAGECONFIG`: designing optional features

`PACKAGECONFIG` ties a feature name to its configure options and its dependencies, so that the three cannot disagree:

```bitbake
PACKAGECONFIG ??= "json"
PACKAGECONFIG[json] = "WITH_JSON=1,WITH_JSON=0,json-c"
PACKAGECONFIG[tls] = "--with-tls,--without-tls,openssl,ca-certificates,,gnutls"
PACKAGECONFIG[gnutls] = "--with-gnutls,--without-gnutls,gnutls,,,tls"
```

The six fields, all optional, are: arguments when enabled, arguments when disabled, `DEPENDS`, `RDEPENDS:${PN}`, `RRECOMMENDS:${PN}`, and conflicting features.

The arguments accumulate in `PACKAGECONFIG_CONFARGS`. The `autotools`, `cmake`, `meson`, and `cargo` classes pass this variable to the tool. With a plain makefile, do it yourself:

```bitbake
EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}' ${PACKAGECONFIG_CONFARGS}"
```

Design rules:

- **Always fill the second field.** With an empty one, a configure script that detects libraries can turn the feature on by itself.
- **Use the weak default `??=`** so that a distro can replace the list. Features that depend on the distro use `bb.utils.filter('DISTRO_FEATURES', 'systemd pam', d)`.
- **Name the feature, not the library**, unless users know the library by name.
- **Change features outside of the recipe** with `PACKAGECONFIG:append:pn-boardinfo = " tls"` in the distro configuration, or in an append file. A plain assignment in an append file drops the features that a later version adds to the defaults.

A flag in `PACKAGECONFIG` that has no definition is reported by the `invalid-packageconfig` check. It catches typing errors and features that upstream removed.

## 10.7 Recipe style guide and `bitbake-layers create-layer` templates

The project recommends an order for variables: description, license, dependencies, sources, `inherit`, configuration, tasks, then packaging. Reviewers find what they look for, and diffs stay small. The order also has a function in one case: some variables must be set before the class that reads them, such as `PACKAGE_ARCH` before `inherit packagegroup`.

```bitbake
SUMMARY = "..."
HOMEPAGE = "..."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=..."
DEPENDS = "json-c"
SRC_URI = "..."
SRC_URI[sha256sum] = "..."

inherit pkgconfig systemd

PACKAGECONFIG ??= ""
EXTRA_OEMAKE = "..."
SYSTEMD_SERVICE:${PN} = "app.service"

do_install() {
    ...
}

FILES:${PN} += "..."
RDEPENDS:${PN} = "..."
BBCLASSEXTEND = "native"
```

Two habits complete the order. Use the path variables (`${bindir}`, `${sysconfdir}`, `${systemd_system_unitdir}`) instead of literal paths, because distros move them. Use `install -d` and `install -m` instead of `cp -r`, which copies the owner and the mode of your build host.

`bitbake-layers create-layer` creates a layer with a valid `layer.conf`, a README, a license, and an example recipe:

```bash
# In the build directory
bitbake-layers create-layer --add-layer ../meta-acme
```

The example recipe only prints a banner. To start from real sources, `devtool add` and `recipetool create` ([Chapter 15](15-patches-devtool.md)) analyze them and fill in the license, the checksums, and the class. Their output is a draft: check the license and the dependencies before you commit.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `LIC_FILES_CHKSUM points to an invalid file` | `S` is wrong, or upstream renamed the file | List `${UNPACKDIR}`, then fix `S` or the file name |
| `S should be set relative to UNPACKDIR` | Recipe written for an older release | Remove the assignment, or replace `WORKDIR` with `UNPACKDIR` |
| `Unable to get checksum for ... SRC_URI entry ...: file could not be found` | File not in `FILESPATH` | Print `FILESPATH`, and check the colon in `FILESEXTRAPATHS` |
| `Nothing PROVIDES 'x'` | A package name in `DEPENDS` | Use the recipe name. `oe-pkgdata-util lookup-recipe` finds it |
| `Nothing RPROVIDES 'x'` | A recipe name in `RDEPENDS` | Use the package name |
| A feature disappears after an upgrade | Upstream renamed a configure option | Read the `unknown-configure-option` message, and compare `log.do_configure` |

## Summary

- The file name gives the name and the version. Use `~` for pre-releases, `+git` for snapshots, and `PE` only when versions go backward.
- `LICENSE` is mandatory, and `LIC_FILES_CHKSUM` turns a license change into a build error.
- Sources live in `UNPACKDIR`. The default `S` fits release archives and Git repositories.
- `DEPENDS` takes recipes, and `RDEPENDS` takes packages. Library dependencies are found automatically.
- `PACKAGECONFIG` keeps a feature, its options, and its dependencies together.

Practice with [Lab 5](../../labs/lab-05-recipe/README.md).

## Review questions

1. Upstream releases `2.0rc1`, then `2.0`. How do you name the recipe for the release candidate, and what happens on devices if you use `2.0rc1`?
2. A recipe has `file://app.conf` and must install a different file on one family of machines. Which two changes do you make?
3. Why should `LIC_FILES_CHKSUM` not point to `${COMMON_LICENSE_DIR}` when the sources contain a license file?
4. A program calls `libcurl` functions and runs `tar` with `popen()`. Which variables do you set, and which dependency do you leave out?
5. What can go wrong when the second field of a `PACKAGECONFIG` entry is empty?
6. A recipe from an old layer sets `S = "${WORKDIR}/git"`. What do you write instead on 6.0, and why?
