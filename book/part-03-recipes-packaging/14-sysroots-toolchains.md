# Chapter 14. Sysroots and toolchains

The build creates its own compilers and gives each recipe a private view of the headers and libraries it asked for. This chapter shows where these files come from, how they are named, and which settings change the code that comes out.

## Objectives

After this chapter, you can:

- Read an OpenEmbedded triplet, and say which machine a program runs on.
- Explain why a header is or is not visible to a recipe.
- Tell `native`, `cross`, `cross-canadian`, and `nativesdk` recipes apart.
- Choose a C library, a compiler, and a tune, and estimate the cost of a change.

## 14.1 Build, host, and target triplets in OpenEmbedded

Three roles, as in the GNU conventions:

| Role | Question | Variable |
|---|---|---|
| Build | Where does the compiler run now? | `BUILD_SYS` |
| Host | Where will the result run? | `HOST_SYS` |
| Target | If the result is itself a compiler, for what does it generate code? | `TARGET_SYS` |

A triplet joins the architecture, the vendor, and the operating system. For a normal recipe, `HOST_SYS` and `TARGET_SYS` are equal. They are different only for toolchains:

| Recipe | `BUILD_SYS` | `HOST_SYS` | `TARGET_SYS` |
|---|---|---|---|
| `zlib` | `x86_64-linux` | `aarch64-oe-linux` | `aarch64-oe-linux` |
| `zlib-native` | `x86_64-linux` | `x86_64-linux` | `x86_64-linux` |
| `gcc-cross-aarch64` | `x86_64-linux` | `x86_64-linux` | `aarch64-oe-linux` |
| `nativesdk-zlib` | `x86_64-linux` | `x86_64-oesdk-linux` | `x86_64-oesdk-linux` |

The vendor field is `-oe` by default (`TARGET_VENDOR`), and Poky sets `-poky`. It makes the prefix of the tools unique (`aarch64-oe-linux-gcc`), so a cross compiler installed on the workstation cannot be used by accident. On 32-bit Arm, the operating system part carries the ABI: `linux-gnueabi`, or `linux-musleabi`.

A makefile that wants a prefix gets it from `${TARGET_PREFIX}`. Do not write the triplet in a recipe, because the vendor changes with the distro.

## 14.2 Recipe-specific sysroots and `SYSROOT_DIRS`

A recipe sees only what it declares. `do_prepare_recipe_sysroot` fills two directories in the work directory from the outputs of the recipes in `DEPENDS`:

- `recipe-sysroot/` (`STAGING_DIR_TARGET`) holds the headers and libraries of the target.
- `recipe-sysroot-native/` (`STAGING_DIR_NATIVE`) holds programs for the build host, including the cross compiler.

The files come from `tmp/sysroots-components/`, where each recipe has its own tree. BitBake links or copies them, fixes absolute paths, and records a manifest so that it can remove them when `DEPENDS` changes.

The compiler receives `--sysroot=.../recipe-sysroot` as part of `CC` (`TOOLCHAIN_OPTIONS`). It never looks in `/usr/include` of the workstation. A build system that calls the compiler without the content of `CC`, only its first word, loses this option. The usual message is `stdio.h: No such file or directory`.

```mermaid
classDiagram
    direction LR
    class rec["boardinfo : Recipe"] {
        DEPENDS = json-c, pkgconf-native
        + defaults
    }
    class tgt["recipe-sysroot : Target files"] {
        /usr/include
        /usr/lib
        /usr/share/pkgconfig
    }
    class nat["recipe-sysroot-native : Host tools"] {
        /usr/bin/pkg-config
        /usr/bin/aarch64-oe-linux/
    }
    class libs["Target components"] {
        glibc: stdio.h, libc.so.6
        gcc-runtime, libgcc
        json-c: json.h, libjson-c.so
    }
    class tools["Native and cross components"] {
        gcc-cross-aarch64
        pkgconf-native
    }
    rec *-- tgt
    rec *-- nat
    tgt <-- libs : hard links
    nat <-- tools : hard links
```

*Figure D14.2. Sysroot content of one recipe.*

`SYSROOT_DIRS` decides what a recipe exports: `${includedir}`, `${libdir}`, `${base_libdir}`, `${nonarch_base_libdir}`, `${datadir}`, and `/sysroot-only`. `SYSROOT_DIRS_IGNORE` removes documentation, locales, and similar files from this set. Native recipes also export programs and configuration, because these can run.

Consequences:

- A target program such as `foo-config` in `${bindir}` is not exported. Inherit `binconfig` for old libraries that rely on it, or use `pkg-config`.
- A file that helps other recipes but must not be installed on the target goes under `${D}/sysroot-only`. The packaging code leaves it out.
- The sysroot also contains the dependencies of your dependencies, because a header often includes another one. Do not rely on them: declare what you include directly.

> **Note:** For a file that exists on the workstation but not in the build, look at `HOSTTOOLS` in `bitbake.conf`. `PATH` in a task contains only the native sysroot and the host programs listed there.

## 14.3 `native`, `cross`, `cross-canadian`, and `nativesdk`

The same sources can be built for several places:

| Variant | Runs on | Generates code for | Used by |
|---|---|---|---|
| `foo` (target) | Device | | Images |
| `foo-native` | Build host | | Other recipes, during the build |
| `gcc-cross-<arch>` | Build host | Device | Every target recipe |
| `gcc-crosssdk-<sdk>` | Build host | SDK machine | `nativesdk` recipes |
| `nativesdk-foo` | SDK machine | | Developers, in the SDK |
| `gcc-cross-canadian-<arch>` | SDK machine | Device | Developers, in the SDK |

"Canadian" is the traditional name of a cross compiler that is itself cross-compiled. The build host makes a compiler that runs on another machine (the SDK host) and generates code for a third one (the device).

One recipe can provide several variants:

```bitbake
BBCLASSEXTEND = "native nativesdk"

# Different values for each variant
DEPENDS = "openssl"
DEPENDS:append:class-target = " systemd"
EXTRA_OECMAKE:append:class-native = " -DBUILD_DAEMON=OFF"
```

`BBCLASSEXTEND` adjusts the names in `DEPENDS`: for the native variant, `openssl` becomes `openssl-native`. The overrides `class-target`, `class-native`, and `class-nativesdk` select the rest. Write a separate `foo-native_1.0.bb` only when the native version has nothing in common with the target one.

Native recipes produce no package. Their installation path contains the sysroot, so `${bindir}` in a native recipe is already an absolute path on the build host.

## 14.4 Toolchain bootstrap: binutils, GCC, and the C library

A C library needs a compiler, and a complete compiler needs a C library. The build breaks the circle by building the support library of GCC twice:

```mermaid
flowchart TD
    N["Host compiler and -native libraries<br/>(gmp, mpfr, libmpc)"] --> B["binutils-cross<br/>assembler and linker"]
    B --> G["gcc-cross<br/>C and C++ compilers"]
    N --> G
    G --> LI["libgcc-initial<br/>minimal support, no libc"]
    H["linux-libc-headers"] --> C["glibc or musl"]
    LI --> C
    G --> C
    C --> LG["libgcc<br/>final version"]
    LG --> R["gcc-runtime<br/>libstdc++, libgomp, ..."]
    C --> R
    R --> A["Every other target recipe"]
```

*Figure D14.1. Toolchain bootstrap order.*

The compiler itself is built once. `libgcc-initial` is only used to build the C library, and it never reaches an image.

`virtual/cross-cc`, `virtual/libc`, and `virtual/compilerlibs` are the names in the default `DEPENDS`. That is why a change to `glibc` or `gcc` gives a new signature to almost everything. Schedule such changes, for example a CVE fix in glibc, as a full rebuild. Hash equivalence limits the damage only when the output is identical.

`linux-libc-headers` contains the user space API headers of one kernel version. It has nothing to do with the kernel that you boot. It may be newer than your vendor kernel, since programs must handle `ENOSYS` anyway. Do not replace it to match your board. A program that needs a private header of your driver should carry a copy.

The versions are pinned together: `GCCVERSION`, `GLIBCVERSION`, and others in `tcmode-default.inc`. OE-Core 6.0 has GCC 15, glibc 2.43, and binutils 2.46. Print the exact value for your release with `bitbake-getvar -r gcc PV`.

## 14.5 Choosing the C library (glibc or musl) and the compiler (GCC or Clang)

The distro chooses the C library with one variable:

```bitbake
# conf/distro/acme.conf
TCLIBC = "musl"
```

| | glibc | musl |
|---|---|---|
| Size | Larger | Much smaller, one file |
| Compatibility | Reference for binary software | Vendor binaries for glibc do not run |
| Name service, locales | Full NSS and locales | Simplified, UTF-8 oriented |
| Default thread stack | Large | Small, so recursive code can crash |
| Fits | Most products | Small images without prebuilt binaries |

Third-party binaries usually decide. One vendor library built for glibc is enough to exclude musl. `TCLIBC` also accepts `newlib`, `picolibc`, and `baremetal` for firmware without Linux.

Clang is part of OE-Core in 6.0. The settings exist at two levels:

```bitbake
# Distro or local configuration: everything that supports it
PREFERRED_TOOLCHAIN_TARGET = "clang"

# In a recipe: this recipe only
TOOLCHAIN = "clang"
```

A recipe that does not build with Clang sets `TOOLCHAIN = "gcc"`, as `glibc` does. The override `toolchain-clang` or `toolchain-gcc` is active in each recipe, so you can write `CFLAGS:append:toolchain-clang = " -Wno-..."`.

> **Legacy LTS (5.0):** In Scarthgap, Clang comes from the separate `meta-clang` layer, with other variable names. Remove that layer when you migrate, instead of using both.

Mixing the two compilers for C code in one image works, because they share the ABI and `libstdc++` by default. The benefit is often in the diagnostics, the sanitizers, or link-time optimization, not in speed. Measure before you switch a product.

## 14.6 `TUNE_FEATURES`, `DEFAULTTUNE`, and package architectures

A **tune** is a named set of processor features and of the ABI. The machine includes a tune file, and `DEFAULTTUNE` selects one of the names in it:

```bitbake
# conf/machine/acme-gateway.conf
DEFAULTTUNE = "cortexa53-crypto"
require conf/machine/include/arm/armv8a/tune-cortexa53.inc
```

From this name, the tune file derives:

| Variable | Example | Role |
|---|---|---|
| `TUNE_FEATURES` | `aarch64 crc cortexa53 crypto` | What the processor can do |
| `TUNE_CCARGS` | `-mcpu=cortex-a53+crc+crypto ...` | Compiler options, included in `CC` |
| `TUNE_PKGARCH` | `cortexa53-crypto` | Architecture written in the packages |
| `PACKAGE_EXTRA_ARCHS` | `aarch64 armv8a ... cortexa53` | Compatible architectures, from general to specific |

`bitbake-getvar` shows the real values for your machine. Do not add `-mcpu` to `CFLAGS`: it would not enter the package architecture, and two machines with different options would share one package.

Each recipe has a `PACKAGE_ARCH`:

- **`all`** for scripts and data (`allarch`)
- **`${TUNE_PKGARCH}`**, the default, for compiled code. Machines with the same tune share the packages and the cache.
- **`${MACHINE_ARCH}`** for anything that depends on the board: the kernel, bootloaders, or a configuration file for one machine

BitBake changes `PACKAGE_ARCH` to `${MACHINE_ARCH}` by itself in one case: when a `file://` source comes from a directory named after the machine. In other cases, you decide. A wrong choice in one direction costs build time. A wrong choice in the other direction puts the file of machine A on machine B.

For a product family, a common lower tune saves build time and storage. Three boards with Cortex-A53, A55, and A72 can all use `armv8a-crc`. The loss of speed is small for most software. Keep the specific tune for the one recipe that needs it.

## 14.7 Multilib

Multilib builds a second set of libraries with another ABI, typically 32-bit libraries on a 64-bit system, for an old vendor program:

```bitbake
# conf/local.conf or the distro configuration
require conf/multilib.conf
MULTILIBS = "multilib:lib32"
DEFAULTTUNE:virtclass-multilib-lib32 = "armv7vethf-neon"

IMAGE_INSTALL:append = " lib32-glibc lib32-libstdc++ lib32-acme-legacy"
```

Every target recipe now has a `lib32-` variant, built only on request. The variant has its own `MLPREFIX`, `TARGET_SYS`, and `baselib`. The class renames the dependencies, so `lib32-acme-legacy` pulls in `lib32-json-c`. In an image name, `lib32-` gives a complete 32-bit user space on the 64-bit kernel.

Points to check:

- **The library directories must differ.** The tunes for AArch64 set `BASE_LIB` to `lib64`, but `baselib` is `lib` in every ABI until `multilib.conf` is included. Including it moves the 64-bit libraries to `/usr/lib64`. This rebuilds everything and breaks scripts with literal paths.
- **The kernel must support 32-bit programs** (`CONFIG_COMPAT`), and so must the processor. Some recent Arm cores have no 32-bit mode.
- **Programs with the same path conflict.** The package manager accepts it when the files are identical or when one ELF class has priority. Install only the 32-bit *libraries* that you need.
- **Parsing takes longer**, because each recipe is parsed once more.

If you need one library, compare with the alternatives: a container with a 32-bit user space, or a new build of the program. Multilib is for the case where both sets must live together for years.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `fatal error: foo.h: No such file or directory` | Missing `DEPENDS` | Find the recipe with `oe-pkgdata-util find-path '*/foo.h'` |
| `stdio.h: No such file` or `cannot find crt1.o` | The compiler runs without `--sysroot` | Pass the complete `${CC}`, not only the program name |
| `skipping incompatible .../libfoo.so when searching` | A native library in the search path of the target | Remove `-L/usr/lib` from the makefile |
| A tool is not found, although it is installed on the host | It is not in `HOSTTOOLS` | Add the `-native` recipe to `DEPENDS` |
| A program stops with `Illegal instruction` | Tune too high for the processor | Check `TUNE_CCARGS`, and `/proc/cpuinfo` on the device |
| `not found` when starting a program that exists | The dynamic loader is missing: other ABI or C library | `readelf -l program`, and look at the interpreter |

## Summary

- Host and target differ only for compilers. The vendor field protects from tools of the workstation.
- Each recipe has private sysroots that contain only its declared dependencies.
- The support library of GCC is built twice, so that the C library can be built in between.
- The C library, the compiler, and the tune are distro or machine decisions, and each one rebuilds everything.
- The package architecture must be as general as possible, but never more general than the content.

This chapter has no lab of its own. In [Lab 5](../../labs/lab-05-recipe/README.md), look at the two sysroots of your recipe before you clean up.

## Review questions

1. For `gcc-cross-canadian-aarch64`, give the build, host, and target systems when the SDK runs on a 64-bit x86 machine.
2. A recipe compiles without `zlib` in `DEPENDS`, although it includes `zlib.h`. How is this possible, and why should you correct it?
3. Why is `libgcc` built before and after the C library?
4. Two boards share the tune `cortexa53`. A recipe installs a different `app.conf` for each one through an `if` on `MACHINE` in `do_install`. What goes wrong, and what is the fix?
5. A supplier gives you a closed library for AArch64. Which decision about the distro may already be made for you, and how do you check?
