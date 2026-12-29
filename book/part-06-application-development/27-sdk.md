# Chapter 27. SDK and extensible SDK

An SDK lets a developer compile for the target without running BitBake. This chapter explains what the two SDK types contain, how to control that content, and how to keep an SDK consistent with the images it targets.

## Objectives

After this chapter, you can:

- Choose between the standard SDK, the extensible SDK, and a sysroot taken from the build directory.
- Add a library or a host tool to an SDK, and explain which variable controls which side.
- Build a CMake or Meson project with the SDK and no change to the project.
- Detect that an SDK and an image no longer match.

## 27.1 Standard SDK: `populate_sdk`, content, and customization

Every image recipe has a `do_populate_sdk` task:

```bash
# In the build directory
bitbake -c populate_sdk training-image
```

The result in `tmp/deploy/sdk/` is a self-extracting shell script, with a manifest for each side of the SDK. The name comes from `SDK_NAME` and `SDK_VERSION`:

```text
oecore-training-image-x86_64-cortexa57-qemuarm64-toolchain-nodistro.0.sh
oecore-training-image-x86_64-cortexa57-qemuarm64-toolchain-nodistro.0.host.manifest
oecore-training-image-x86_64-cortexa57-qemuarm64-toolchain-nodistro.0.target.manifest
```

An SDK is made of two root filesystems, assembled by the package manager from the same packages as the images:

- The **host sysroot** holds programs that run on the developer's workstation: compiler, binutils, GDB, CMake, Meson, `pkgconf`, and QEMU. They come from `nativesdk-` and `cross-canadian` recipes, and use their own C library. This is why the SDK runs on distributions other than the one that built it.
- The **target sysroot** holds the packages of the image, and for each of them the matching `-dev`, `-dbg`, and `-src` packages.

```mermaid
flowchart TB
    ENV["environment-setup-cortexa57-oe-linux<br/>CC, CFLAGS, PKG_CONFIG_*, CMAKE_TOOLCHAIN_FILE"]
    subgraph HOST["Host sysroot: x86_64-oesdk-linux"]
        CROSS["Cross toolchain<br/>gcc, binutils, gdb"]
        TOOLS["Build tools<br/>cmake, meson, pkgconf"]
        LIBC["Own C library<br/>and loader"]
    end
    subgraph TARGET["Target sysroot: cortexa57-oe-linux"]
        IMG["Packages of the image"]
        DEV["-dev packages<br/>headers, .so links, .pc files"]
        DBG["-dbg and -src packages<br/>symbols and sources"]
    end
    ENV --> CROSS
    ENV --> TOOLS
    CROSS -->|"runs with"| LIBC
    TOOLS -->|"runs with"| LIBC
    CROSS -->|"--sysroot"| DEV
    DEV -->|"links to"| IMG
    DBG -->|"describes"| IMG
```

*Figure D27.2. Content of a standard SDK.*

Three variables in the image recipe or the distro configuration cover most needs:

| Variable | Effect | OE-Core default |
|---|---|---|
| `SDKIMAGE_FEATURES` | Complementary packages added for each installed package | `dev-pkgs dbg-pkgs src-pkgs`, and `doc-pkgs` with the `api-documentation` distro feature |
| `SDKMACHINE` | Architecture of the workstation, for example `aarch64` | Architecture of the build host |
| `SDK_TOOLCHAIN_LANGS` | Extra languages: `go`, `rust` | Empty |

For example, if a product ships no static libraries but one team links statically, add them to the SDK only:

```bitbake
# In the image recipe
SDKIMAGE_FEATURES:append = " staticdev-pkgs"
```

The installer is a shell script followed by an archive. Install it without questions like this:

```bash
./oecore-training-image-x86_64-cortexa57-qemuarm64-toolchain-nodistro.0.sh -y -d ~/sdk/training
```

Programs in the host sysroot contain the absolute path of their loader. The installer rewrites this path in every binary, so an SDK that you move or copy to another directory stops working. Install it again instead.

Then load the environment, in one terminal per SDK:

```bash
. ~/sdk/training/environment-setup-cortexa57-oe-linux
$CC -o hello hello.c
```

`CC` contains the tuning flags and the `--sysroot` option, not only the name of the compiler. A Makefile that sets `CC = gcc` or calls `aarch64-oe-linux-gcc` directly loses them.

## 27.2 Extensible SDK, and running SDK workflows directly from a build

The **extensible SDK** (eSDK) is built with `bitbake -c populate_sdk_ext training-image`. It is not a pair of sysroots but a packaged build system: BitBake, the layers, a locked configuration, and shared state objects. The installer unpacks them and runs BitBake once to create the sysroots. Developers then use `devtool` in it, and can add a library with `devtool sdk-install`.

The configuration is locked: `conf/locked-sigs.inc` pins the signatures of the tasks, so the eSDK reuses the objects of the platform team instead of rebuilding them.

| | Standard SDK | Extensible SDK |
|---|---|---|
| Task | `do_populate_sdk` | `do_populate_sdk_ext` |
| Adds a library | No, needs a new SDK | `devtool sdk-install` |
| Works on recipes | No | `devtool add`, `modify`, `build` |
| Update | New installer | `devtool sdk-update` from a server filled with `oe-publish-sdk` |
| Restrictions | Also for another host architecture (`SDKMACHINE`) | Host architecture equal to the build host, default multiconfig only |

`SDK_EXT_TYPE` selects the delivery. With `full`, the default, the objects are in the installer, which makes it large. With `minimal`, the installer stays small and downloads objects from the mirror you configure:

```bitbake
# conf/distro/acme.conf
SDK_EXT_TYPE = "minimal"
```

```bitbake
# conf/sdk-extra.conf in a layer: copied into the configuration of the eSDK only
SSTATE_MIRRORS = "file://.* https://cache.example.com/sstate/PATH;downloadfilename=PATH"
```

Since the eSDK is a build system in a box, a normal build directory can do the same job. If your developers can clone the layers and reach the sstate mirror, they need no installer at all:

```bash
# In the build directory: a toolchain and shared sysroots, like a standard SDK
bitbake meta-ide-support
bitbake build-sysroots -c build_native_sysroot
bitbake build-sysroots -c build_target_sysroot
. tmp/deploy/images/qemuarm64/environment-setup-qemuarm64-oe-linux
```

`build-sysroots` collects everything already present in the sysroot components for this machine. Build the libraries you need first, or they will be missing. `devtool ide-sdk`, described in [Chapter 28](28-debugging-profiling.md#283-devtool-ide-sdk-with-vs-code), wraps these steps and also writes the IDE configuration.

```mermaid
flowchart TD
    A["Who compiles the application?"] --> B(["Can they use the layers<br/>and the sstate mirror?"])
    B -->|No| C(["Do they add libraries<br/>or change recipes?"])
    C -->|No| D["Standard SDK"]
    C -->|Yes| E["Extensible SDK"]
    B -->|Yes| F(["Do they work on the source<br/>of an existing recipe?"])
    F -->|Yes| G["devtool modify,<br/>then devtool ide-sdk"]
    F -->|"No, separate project"| H["Shared sysroots:<br/>devtool ide-sdk -m shared"]
```

*Figure D27.1. Choosing between SDK workflows.*

In practice, a supplier or a large application team gets a standard SDK. A small team that shares the repository with the platform works in the build directory. The eSDK fits between them: use it when a team needs `devtool`, but must not depend on your Git servers.

## 27.3 `TOOLCHAIN_TARGET_TASK`, `TOOLCHAIN_HOST_TASK`, and CMake or Meson integration

Two variables list packages for the two sysroots. Image recipes append the packages of the image to the first one.

```bitbake
# In the image recipe

# Target side: a library that applications need and the image does not install.
TOOLCHAIN_TARGET_TASK:append = " curl-dev"

# Host side: a code generator that runs on the workstation.
TOOLCHAIN_HOST_TASK:append = " nativesdk-python3-jinja2"
```

Keep these rules in mind:

- Use `:append`. The defaults are weak assignments, and an earlier `+=` in a configuration file would replace them. The cross toolchain would then be missing.
- Values are **package** names. On the host side they start with `nativesdk-`, so the recipe must support that variant, usually with `BBCLASSEXTEND = "native nativesdk"`.
- A target library that is in the SDK and not in the image compiles and then fails on the device. Prefer to add the library to the image, and treat each entry in `TOOLCHAIN_TARGET_TASK` as an exception that you can justify.

### CMake

The environment script exports `CMAKE_TOOLCHAIN_FILE`. CMake reads this variable, so the usual commands cross-compile without an option:

```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug
cmake --build build
```

The toolchain file does three things: it sets the sysroot, takes the flags from `CFLAGS` and `CXXFLAGS`, and restricts `find_library()`, `find_path()`, and `find_package()` to the target sysroot. Programs are still searched on the host, because the target ones cannot run.

The flags contain `-O2`. With `CMAKE_BUILD_TYPE=Debug`, CMake adds `-g` after them, and the code stays optimized. For a comfortable debug session, set the flags of the build type, which come last:

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_FLAGS_DEBUG="-Og -g"
```

A project that ships its own toolchain file, or a preset that sets `CMAKE_TOOLCHAIN_FILE`, wins over the environment. Remove this setting for SDK builds.

### Meson

Meson does not read cross-compilation settings from the environment. The SDK contains a wrapper that adds `--cross-file` and `--native-file` to `meson setup`, and unsets `CC` and similar variables, which Meson would take for the native compiler. The usual commands work here too:

```bash
meson setup build
meson compile -C build
```

Check the line `Build type: cross build` in the output. If it says `native build`, another `meson` comes first in `PATH`, for example one installed with `pip` in a virtual environment.

### Test the SDK

An SDK that nobody tests breaks silently. The `testsdk` class installs it in a temporary directory and builds small Autotools, CMake, Meson, and Makefile projects:

```bash
# conf/local.conf: IMAGE_CLASSES += "testsdk"
bitbake -c testsdk training-image
```

[Chapter 30](../part-07-quality-ci/30-automated-testing.md#304-testsdk-and-oe-selftest) shows how to add a test of your own.

## 27.4 SDK distribution, versioning, and compatibility with target images

An application compiled with an SDK works on an image when the libraries of the image provide every symbol that the application needs. Three situations matter:

| Situation | Result |
|---|---|
| SDK and image from the same build | Always compatible |
| SDK older than the image, same release branch | Normally works: stable branches avoid ABI changes |
| SDK newer than the image, or another release | Can fail at start with a missing symbol version or library |

The error in the last case looks like this:

```text
/usr/lib/libc.so.6: version `GLIBC_2.43' not found (required by ./app)
```

Therefore compile against the **oldest** image that must run the application, and publish an SDK with every image release.

By default, `SDK_VERSION` is a fixed value for `nodistro` and the distro version for Poky. Installers from different builds then have the same name. Set a version that identifies the release in your distro configuration:

```bitbake
# conf/distro/acme.conf
DISTRO_VERSION = "3.2.1"
SDK_NAME_PREFIX = "acme"
SDK_VERSION = "${DISTRO_VERSION}"
SDKPATHINSTALL = "/opt/acme/${SDK_VERSION}"
```

The environment script exports `OECORE_SDK_VERSION` and `OECORE_DISTRO_VERSION`. Record them in the application, and compare them with `/etc/os-release` on the target when a problem is reported:

```bash
$CC -DSDK_VERSION="\"$OECORE_SDK_VERSION\"" -o app app.c
```

Before you publish, compare the target manifest of the SDK with the manifest of the image. Every library in both files must have the same version. Archive together, for each release: the image, its manifest, the SDK installer, its two manifests, and the debug file system described in [Chapter 28](28-debugging-profiling.md).

> **Note:** The SDK contains the same open source packages as the image, plus the toolchain. When you give an SDK to a supplier or a customer, you distribute this software. License obligations apply to the SDK as they do to the image: see [Chapter 32](../part-08-security-compliance/32-license-compliance.md).

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Your environment is misconfigured, you probably need to 'unset LD_LIBRARY_PATH'` | `LD_LIBRARY_PATH` is set in the shell, and would break the host tools | Unset it, and find the profile script that sets it |
| `No such file or directory` when running the cross compiler | The SDK was moved after installation: the loader path is wrong | Install it again in the new place |
| A header is missing, but the library is on the target | The `-dev` package that holds the header does not match an installed package | Find it with `oe-pkgdata-util find-path '*/header.h'`, and add it to `TOOLCHAIN_TARGET_TASK` |
| `cannot execute binary file` during the build | The project runs a program that it has just compiled for the target | Build the generator for the host, or provide it as a `nativesdk-` package |
| The program starts on QEMU but not on the board | SDK built for another `MACHINE` with a different tuning | Check the prefix of the environment script, and build one SDK for each tuning |

## Summary

- A standard SDK is two root filesystems: host tools with their own C library, and the target packages with their development files.
- `TOOLCHAIN_TARGET_TASK` and `TOOLCHAIN_HOST_TASK` extend the two sides. Always use `:append`.
- The extensible SDK packages a locked build system. A normal build directory with a shared cache offers the same workflow without an installer.
- CMake and Meson cross-compile without options once the environment script is loaded.
- Publish a versioned SDK with each image, and compile against the oldest image you support.

Practice with [Lab 12](../../labs/lab-12-sdk-debug/README.md).

## Review questions

1. Why does the host sysroot of an SDK have its own C library, and what does the installer change in the binaries?
2. A developer needs `protoc` during the build and `libprotobuf` at run time. Which variable, and which kind of package, serves each need?
3. An application links in the SDK, but the target reports `cannot open shared object file`. How can this happen when the SDK comes from the image recipe?
4. A project is configured with `CMAKE_BUILD_TYPE=Debug` in the SDK environment, but GDB shows many variables as `<optimized out>`. Why?
5. Your developers can clone the layers and read the sstate mirror. What does the extensible SDK still offer them?
6. You support images 3.0 and 3.2 in the field with one application binary. Which SDK do you use, and why?
