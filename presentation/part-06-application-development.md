# Part VI: Application development

SDKs, remote debugging, and profiling for teams that do not write recipes

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 27 | SDK and extensible SDK | Lab 12 |
| 28 | Debugging and profiling | Lab 12 |

> **Trainer:** Ask who builds the applications in each participant's company, and what these people have installed on their machines today. The answers decide how much time to spend on each SDK type.

## What an application developer needs

- The compiler and the flags of the product
- The headers and libraries of **this** image
- A way to deploy and debug in seconds
- No knowledge of recipes

An application compiled with other flags, or against other libraries, may start on the bench and fail in the field.

## Content of a standard SDK

| Side | Content | Extended by |
|---|---|---|
| Host sysroot | Cross toolchain, CMake, Meson, own C library | `TOOLCHAIN_HOST_TASK` |
| Target sysroot | Packages of the image, `-dev`, `-dbg`, `-src` | `TOOLCHAIN_TARGET_TASK` |
| Environment script | `CC`, `CFLAGS`, `PKG_CONFIG_*`, CMake settings | |

> **Trainer:** Point out that both sides are root file systems, built from packages like an image. This explains why the same variables and features apply.

## Build it, install it, use it

```bash
# In the build directory
bitbake -c populate_sdk training-image

# On the workstation, in a new shell
./oecore-training-image-*.sh -y -d ~/sdk/training
. ~/sdk/training/environment-setup-cortexa57-oe-linux
$CC -o hello hello.c
```

- Never move an installed SDK: its paths are inside the binaries.
- Never replace `$CC` with the bare compiler name.

## Add to the SDK

```bitbake
# Target side: package names
TOOLCHAIN_TARGET_TASK:append = " curl-dev"

# Host side: nativesdk- packages
TOOLCHAIN_HOST_TASK:append = " nativesdk-python3-jinja2"
```

- Use `:append`, never `+=`: the defaults are weak.
- A library that is in the SDK and not in the image links, then fails on the device.

## Standard or extensible

| | Standard | Extensible |
|---|---|---|
| Content | Two sysroots | Locked build system and shared state |
| Adds a library | New SDK | `devtool sdk-install` |
| Works on recipes | No | `devtool` |
| Update | New installer | `devtool sdk-update` |

With access to the layers and to the shared cache, a build directory does the same as the extensible SDK.

## Which workflow

{{diagram D27.1}}

> **Trainer:** Let each participant follow the diagram for their own team. The usual mistake is an extensible SDK for people who only need a compiler.

## CMake and Meson

```bash
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug \
      -DCMAKE_C_FLAGS_DEBUG="-Og -g"

meson setup build        # must print "Build type: cross build"
```

- No option for the cross build: the environment is sufficient.
- The SDK flags contain `-O2`. Without `-Og`, a Debug build stays optimized.

## Compatibility with the target

| SDK | Result on the image |
|---|---|
| Same build | Works |
| Older, same release branch | Normally works |
| Newer, or another release | Can fail at start |

- Compile against the **oldest** image in the field.
- Publish a versioned SDK with each image.

> **Trainer:** Ask what the message "version GLIBC_2.43 not found" means. The program was linked against a newer C library than the one on the target.

## Where the symbols are

```text
training-hello        stripped program, on the target
training-hello-dbg    symbols, in .debug/
training-hello-src    sources, in /usr/src/debug/
```

- The **build ID** connects a program to its symbols. Only the exact build matches.
- Generate a debug file system and archive it with each release:

```bitbake
IMAGE_GEN_DEBUGFS = "1"
IMAGE_CLASSES += "image-combined-dbg"
```

## Remote debug session

```bash
# Target
gdbserver :1234 /usr/bin/app

# Host
$GDB ./app
(gdb) set sysroot /path/to/sdk/sysroots/cortexa57-oe-linux
(gdb) target remote board:1234
```

- The target controls the process. The host has the symbols.
- No `set sysroot`: slow start, and no symbols for libraries.
- `gdbserver` has no authentication: never ship it.

> **Trainer:** Show the session live on QEMU before the lab, once with and once without set sysroot.

## `devtool ide-sdk`

```bash
devtool modify --debug-build training-sensor
devtool ide-sdk training-sensor training-image
code workspace/sources/training-sensor
```

- Writes the presets, tasks, and debug configurations of VS Code
- Same compiler, flags, and dependencies as the recipe
- Edit, build, deploy, debug: without BitBake
- `--ide none` gives scripts for any editor

## Choose the tool from the question

| Question | Tool |
|---|---|
| Which system call fails? | `strace` |
| Where does the CPU time go? | `perf` |
| What does the kernel do around this event? | `ftrace` |
| How do kernel and applications interact over minutes? | LTTng |
| How is this value distributed, live? | `bpftrace` |

> **Trainer:** Ask for a performance problem from the group, and choose the tool together. Many start with strace although it changes the timing the most.

## Core dumps from the field

1. **Capture**: `coredump` option of systemd
2. **Limit**: `MaxUse=`, or a crash loop wears out the flash
3. **Identify**: send the exact image version
4. **Analyze**: `set sysroot` to the archived debug file system

A dump contains keys, passwords, and personal data.

## When a task fails

| Look at | To see |
|---|---|
| `temp/log.do_compile` | The output |
| `temp/run.do_compile` | The real script, variables expanded |
| `bitbake -c devshell` | A shell with the environment of the task |
| `bitbake -c pydevshell` | The datastore, interactively |

Read `run.do_compile` before you guess.

## Lab 12. SDK and remote debugging

- Build and install the SDK of `training-image`.
- Compile a CMake program without BitBake.
- Find a wrong loop with GDB on the emulated target.
- Optional: the same with `devtool ide-sdk` and VS Code.

**Result:** breakpoint hit on target.

> **Trainer:** Allow 75 minutes. Build the SDK before the course and share the installer, because the first populate_sdk fetches or builds the whole host toolchain.

## Recap

- An SDK is two root file systems, consistent with one image.
- Compile against the oldest image that you support.
- The build ID decides: archive the debug file system of each release.
- `set sysroot` is the setting that people forget.
- `devtool ide-sdk` removes BitBake from the inner loop.
- Read `run.do_<task>` first.
