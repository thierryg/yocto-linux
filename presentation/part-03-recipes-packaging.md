# Part III: Recipes and packaging

Chapters 10 to 16, labs 5 to 7. Yocto Project 6.0 (Wrynose).

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 10 | Recipe anatomy | 5 |
| 11 | Task pipeline | 5 |
| 12 | Classes and build system integration | 6 |
| 13 | Packaging | 6 |
| 14 | Sysroots and toolchains | |
| 15 | Patches and devtool | 7 |
| 16 | Language ecosystems (self-study) | |

> **Trainer:** Chapters 10 to 13 fill day 3, with labs 5 and 6. Chapters 14 and 15 open day 4, with lab 7. Mention Chapter 16 only if participants use Rust, Go, or Node.js.

## 10. Names and versions

- `boardinfo_1.0.bb` gives `PN` and `PV`. `BPN` and `BP` ignore variants such as `-native`
- Pre-release: `1.5~rc2`, because `1.5rc2` sorts after `1.5`
- Version that goes backward: `PE = "1"`, and keep it forever
- Git snapshot: `PV = "1.0+git"`. The package gets a counter and the revision
- The PR server handles the revision. Do not bump `PR` by hand
- `AUTOREV` never goes in a release branch

## 10. Mandatory metadata

```bitbake
SUMMARY = "Board identification tool"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=6c81fb4d..."

SRC_URI = "https://www.example.com/releases/${BP}.tar.gz"
SRC_URI[sha256sum] = "b3c5..."
```

- `LICENSE` missing: the recipe does not parse
- `LIC_FILES_CHKSUM` turns a license change into a build error
- Point it at the sources, not at `${COMMON_LICENSE_DIR}`

## 10. `S`, `B`, and `UNPACKDIR`

| Variable | Default |
|---|---|
| `UNPACKDIR` | `${WORKDIR}/sources` |
| `S` | `${UNPACKDIR}/${BP}` |
| `B` | `${S}`, or `${WORKDIR}/build` with `cmake` and `meson` |

- Release archive or Git repository: **do not set `S`**
- Local files only: `S = "${UNPACKDIR}"`
- `S` based on `WORKDIR` is an error

> **Trainer:** This is the first thing that breaks when participants bring a recipe from an older release. Ask who still has S = "${WORKDIR}/git" in a layer.

## 10. One recipe, resolved

{{diagram D10.1}}

## 10. Which local file is used?

- Directories, in order: `${BP}/`, `${BPN}/`, `files/`
- Each one is combined with the overrides: distro, machine, architecture, none
- The override wins over the directory

```text
files/app.conf                 # every other machine
files/qemuarm64/app.conf       # MACHINE = "qemuarm64"
```

```bitbake
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
```

## 10. Two kinds of dependencies

| | Build time | Run time |
|---|---|---|
| Variable | `DEPENDS` | `RDEPENDS:${PN}` |
| Contains | Recipe names | Package names |
| Effect | Files in the sysroot | Another package is installed |

- A tool that runs during the build is a `-native` dependency
- Shared libraries: found automatically, do not list them
- Programs, modules, and data files: list them

## 10. `PACKAGECONFIG`

```bitbake
PACKAGECONFIG ??= "json"
PACKAGECONFIG[json] = "WITH_JSON=1,WITH_JSON=0,json-c"
```

- Fields: enabled, disabled, `DEPENDS`, `RDEPENDS`, `RRECOMMENDS`, conflicts
- Always fill the second field: configure scripts detect libraries
- Classes pass the arguments. With a makefile, add `${PACKAGECONFIG_CONFARGS}`
- Change it from the distro: `PACKAGECONFIG:append:pn-boardinfo = " tls"`

## 11. The default task graph

{{diagram D11.1}}

> **Trainer:** Ask which task of a library must finish before a program can compile. The answer is do_populate_sysroot, not do_package. The two arrows between the boxes are the only links to other recipes.

## 11. From source to package

{{diagram D11.2}}

## 11. Contracts to remember

| Task | Rule |
|---|---|
| `do_fetch` | The only standard step with network access |
| `do_unpack` | Empties `UNPACKDIR` first |
| `do_compile` | Runs in `B`. Pass `CC` with `EXTRA_OEMAKE` |
| `do_install` | Writes to `${D}` only, under Pseudo |
| `do_populate_sysroot` | Exports a subset of `D`: `SYSROOT_DIRS` |
| `do_deploy` | Writes to `DEPLOYDIR`, not to `DEPLOY_DIR_IMAGE` |

## 11. Where to look when a package is wrong

```text
tmp/work/<arch>/boardinfo/1.0/
├── sources/            # UNPACKDIR
├── image/              # D, after do_install
├── package/            # stripped, with debug files
├── packages-split/     # one tree per package
├── recipe-sysroot/
├── recipe-sysroot-native/
└── temp/               # log.do_*, run.do_*
```

With `rm_work`, add the recipe to `RM_WORK_EXCLUDE` first.

## 11. A custom task

```bitbake
python do_generate_config() {
    with open("acme-config.h", "w") as f:
        for name in sorted(d.getVar("ACME_FEATURES").split()):
            f.write("#define HAVE_%s 1\n" % name.upper())
}
do_generate_config[dirs] = "${WORKDIR}/generated"
do_generate_config[cleandirs] = "${WORKDIR}/generated"
addtask generate_config after do_patch before do_compile
```

- A position on both sides, its own directory, declared inputs, stable output

## 11. Task flags

| Flag | Effect |
|---|---|
| `[dirs]` | Creates directories, runs in the last one |
| `[cleandirs]` | Empties directories first |
| `[vardeps]` | Adds variables to the signature |
| `[depends]` | Waits for a task of another recipe |
| `[file-checksums]` | Adds a file to the signature |
| `[nostamp]` | Runs in every build, and so does everything after it |

> **Trainer:** nostamp is the usual quick fix for a missing dependency. Show the effect: all the following tasks get a new hash in every build.

## Lab 5: write a recipe from scratch

- A small C program with a makefile written for native builds
- One error at a time: license, compiler, paths, linker flags
- An optional feature with `PACKAGECONFIG`
- Result: the program runs on the target

`labs/lab-05-recipe/`

> **Trainer:** Allow 75 minutes. Let participants read each error before they fix it. The goal is to connect the message to the task.

## 12. Choose the class from the build system

| Class | Your options | `B` |
|---|---|---|
| none (makefile) | `EXTRA_OEMAKE` | `${S}` |
| `autotools` | `EXTRA_OECONF` | `${WORKDIR}/build` |
| `cmake` | `EXTRA_OECMAKE` | `${WORKDIR}/build` |
| `meson` | `EXTRA_OEMESON` | `${WORKDIR}/build` |

Add `pkgconfig` as soon as the sources mention `pkg-config`.

## 12. Class inheritance

{{diagram D12.1}}

## 12. Integration classes

- `systemd`: `SYSTEMD_SERVICE:${PN}`. You install the unit, the class enables it
- `useradd`: `USERADD_PACKAGES`, `USERADD_PARAM:${PN}`. The user exists in `do_install` and on the target
- `update-alternatives`: several packages, one command name
- `update-rc.d`: the same for SysVinit
- `allarch`: scripts and data. `nopackages`: nothing to install. `deploy`: boot files

## 12. Prebuilt vendor binaries

| Message | Answer |
|---|---|
| `already-stripped`, `ldflags` | `INSANE_SKIP:${PN}`, with a comment |
| `dev-elf` | `FILES_SOLIBSDEV = ""`, and add the file to `FILES:${PN}` |
| `file-rdeps` | Find the provider. Do not skip |
| `arch` | Wrong processor. Do not skip |

- `COMPATIBLE_HOST` limits the recipe to one architecture
- `LICENSE_FLAGS = "commercial_${BPN}"` forces an explicit acceptance

## 12. Where a class lives

| Directory | Used with |
|---|---|
| `classes-recipe/` | `inherit` |
| `classes-global/` | `INHERIT` |
| `classes/` | Both |

- Prefix the variables, and document them at the top
- Weak defaults with `??=`
- `do_install:append()` adds. `EXPORT_FUNCTIONS` gives a default
- `SkipRecipe` for a wrong value, at parse time

## 13. Package splitting

{{diagram D13.1}}

## 13. First match wins

```text
-src -dbg -staticdev -dev -doc -locale ${PACKAGE_BEFORE_PN} ${PN}
```

- `${PN}` comes last, because its patterns are wide
- A new package goes in `PACKAGE_BEFORE_PN`, not in `PACKAGES +=`
- A file without a package: `installed-vs-shipped` error
- `CONFFILES` protects the local changes of a user

> **Trainer:** Ask for a prediction with PACKAGES += "${PN}-cli". Most people expect it to work.

## 13. One recipe, several packages

{{diagram D13.2}}

## 13. Relations between packages

| Variable | If the other package is missing |
|---|---|
| `RDEPENDS` | The installation fails |
| `RRECOMMENDS` | It is skipped. Use it for kernel modules |
| `RCONFLICTS` | Cannot be installed together |
| `RPROVIDES`, `RREPLACES` | Use both to rename a package |

The build reads ELF files and `.pc` files, and adds these dependencies itself.

## 13. Package scripts

- They run on the build host with `$D` set, and on the device with `$D` empty
- `pkg_postinst_ontarget`: first boot only
- A read-only image refuses delayed scripts. It is a design review

```bitbake
pkg_postinst:${PN}() {
    if [ -z "$D" ]; then
        systemctl restart acme-agent
    fi
}
```

## 13. Feeds: good in the lab, risky in the field

- `package-index`, an HTTP server, and `PACKAGE_FEED_URIS`
- Needs a PR server, or devices see no upgrade
- Sign the index, **and** check that the device refuses a bad one
- Not atomic, untested combinations, writable root required
- For products: complete image updates with rollback (Chapter 37)

## 13. `oe-pkgdata-util`

```bash
oe-pkgdata-util list-pkgs -p boardinfo
oe-pkgdata-util list-pkg-files -p boardinfo
oe-pkgdata-util find-path '*/libjson-c.so*'
oe-pkgdata-util lookup-recipe libjson-c5
oe-pkgdata-util read-value RDEPENDS boardinfo
```

It knows only what has been built.

## Lab 6: write a reusable class

- Two service recipes with the same twenty lines
- Move the code to `training-service.bbclass`
- The unit file is generated from variables by a custom task
- Result: the packages are the same as before

`labs/lab-06-reusable-class/`

> **Trainer:** Allow 60 minutes. Ask the fast groups to break the interface on purpose, and to compare SkipRecipe with bb.fatal.

## 14. Three roles

| Recipe | Host | Target |
|---|---|---|
| `zlib` | Device | Device |
| `zlib-native` | Build host | Build host |
| `gcc-cross-aarch64` | Build host | Device |
| `nativesdk-zlib` | SDK machine | SDK machine |
| `gcc-cross-canadian-aarch64` | SDK machine | Device |

The vendor field (`-oe`) keeps the tools of the workstation out.

## 14. Private sysroots

{{diagram D14.2}}

## 14. Toolchain bootstrap

{{diagram D14.1}}

## 14. Three expensive choices

- **C library**: `TCLIBC`. musl is small, but one vendor binary for glibc excludes it
- **Compiler**: `PREFERRED_TOOLCHAIN_TARGET = "clang"`, or `TOOLCHAIN` in one recipe
- **Tune**: `DEFAULTTUNE`. Sets the compiler options and the package architecture
- Each one rebuilds everything
- A common lower tune lets a product family share packages and cache

## 14. Package architecture

| `PACKAGE_ARCH` | For |
|---|---|
| `all` | Scripts and data |
| `${TUNE_PKGARCH}` | Compiled code, the default |
| `${MACHINE_ARCH}` | Kernel, boot files, configuration of one board |

- Too specific: slower builds
- Too general: the file of board A lands on board B
- Multilib is for old 32-bit programs. Check the alternatives first

## 15. The devtool cycle

{{diagram D15.1}}

## 15. Commands

| Command | Effect |
|---|---|
| `modify` | Sources with patches as commits |
| `build`, `deploy-target` | Test on a device without a new image |
| `update-recipe` | Write patches, keep working |
| `finish` | Write patches to a layer, end |
| `reset` | End without saving |
| `upgrade` | New version, patches rebased |

Another layer than the one of the recipe: `finish` creates an append file.

## 15. Workspace life cycle

{{diagram D15.2}}

## 15. A patch header

```text
Subject: [PATCH] parser: reject nested arrays deeper than the limit

The depth check used the wrong counter.

CVE: CVE-2026-0000
Upstream-Status: Backport [https://github.com/example/...]
Signed-off-by: Jane Doe <jane.doe@example.com>
```

- `Pending`, `Submitted`, `Backport`, `Denied`, `Inactive-Upstream`, `Inappropriate`
- Missing or misspelled: QA error in 6.0
- Fuzz is an error too: the change can land in the wrong place

## 15. Append file, patch, or fork?

| Situation | Choice |
|---|---|
| Feature or configuration file | `.bbappend` |
| A few fixes | Patches in a `.bbappend`, sent upstream |
| Dozens of patches | A Git fork, rebased at each release |
| Another version | Your recipe, with `PREFERRED_VERSION` |

- An append file has no effect outside its distro or machine
- `%` for changes without a version. A precise version for patches

## Lab 7: patch with devtool

- `training-hello` reports success when it cannot write
- Fix it in a Git tree, and test it
- Store the fix in your layer with a correct header
- Result: a clean patch that passes QA

`labs/lab-07-devtool-patch/`

> **Trainer:** Allow 45 minutes. Ask participants to forget the Upstream-Status line first, so that they see the QA error once.

## 16. Offline by design

{{diagram D16.1}}

> **Trainer:** Self-study chapter. Show this slide and the next one only if time permits.

## 16. What each language costs

| | Python | Rust | Go | Node.js (6.0) |
|---|---|---|---|---|
| Unit | Recipe per module | Crate list | Module list | One archive |
| License data | In each recipe | By hand | Generated | By hand |
| Fix a CVE | One recipe | Each program | Each program | Each archive |

- npm fetchers: disabled in 6.0, back in 6.1
- Who updates the dependencies in five years?

## Recap

- State only what differs from the defaults
- Sources in `UNPACKDIR`, results in `D`, other recipes through the sysroot
- A custom task needs a position, a directory, and declared inputs
- The first package that matches takes the file
- Machine, distro, or recipe: put each decision at the right level
- Work in Git with `devtool`, and send the patch upstream

Next: Part IV, layers, distro, machine, and image.
