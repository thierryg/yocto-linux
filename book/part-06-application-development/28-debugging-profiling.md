# Chapter 28. Debugging and profiling

The target runs stripped binaries and has no compiler. The debugger, the symbols, and the sources therefore stay on the host, and must match the target exactly. This chapter covers interactive debugging, tracing, crash analysis, and the debugging of the build itself.

## Objectives

After this chapter, you can:

- Say where the symbols and sources of a package are, and give them to a debugger without installing them on the target.
- Run a remote debug session by hand and from an IDE.
- Choose a tracing or profiling tool, and enable what it needs in the kernel and in the image.
- Analyze a core dump from a device in the field.
- Find out why a task failed, and reproduce it in the environment of the task.

## 28.1 Debug packages, `-dbg` splitting, and `debuginfod`

OE-Core compiles everything with `-g`. The debug information does not reach the target, because `do_package` splits each binary:

```text
/usr/bin/training-hello                     -> training-hello        (stripped)
/usr/bin/.debug/training-hello              -> training-hello-dbg    (symbols, line tables)
/usr/src/debug/training-hello/1.0/hello.c   -> training-hello-src    (sources)
```

The stripped binary keeps two links to its symbols: the name of the debug file, in the section `.gnu_debuglink`, and a **build ID**, a hash that identifies this exact link result. GDB refuses symbols that do not match, so symbols from "almost the same build" are useless.

`PACKAGE_DEBUG_SPLIT_STYLE` selects the layout:

| Value | Symbols | Sources |
|---|---|---|
| `debug-with-srcpkg` (default) | `.debug/` directory next to the binary | Separate `-src` package |
| `.debug` | `.debug/` directory next to the binary | In the `-dbg` package |
| `debug-without-src` | `.debug/` directory next to the binary | Not packaged |
| `debug-file-directory` | `/usr/lib/debug`, as on Debian and Fedora | In the `-dbg` package |

The source paths in the debug information are target paths, such as `/usr/src/debug/training-hello/1.0`. The compiler option `-ffile-prefix-map` replaces the build paths, which also makes the build reproducible ([Chapter 29](../part-07-quality-ci/29-build-quality.md)).

There are three ways to give the symbols to a debugger.

**A debug file system.** The build creates a second archive, with the symbols and sources of every package of the image. Nothing changes on the target:

```bitbake
# conf/local.conf, or the image recipe
IMAGE_GEN_DEBUGFS = "1"
IMAGE_FSTYPES_DEBUGFS = "tar.zst"
# Copy the binaries of the image into it too, so that it is a complete sysroot.
IMAGE_CLASSES += "image-combined-dbg"
```

**Packages on the target.** `IMAGE_FEATURES += "dbg-pkgs"` installs all `-dbg` packages. This is convenient on QEMU, and often too large for a board.

**A symbol server.** `debuginfod` serves symbols and sources over HTTP, indexed by build ID. GDB asks the server for each binary it meets, so nobody has to find the right archive. To serve the package feed of a build directory:

```bitbake
# conf/local.conf
PACKAGECONFIG:pn-elfutils-native = "debuginfod libdebuginfod"
```

```bash
# In the build directory
bitbake elfutils-native
oe-debuginfod

# On the machine that runs GDB
export DEBUGINFOD_URLS="http://buildhost.example.com:8002/"
```

> **Warning:** `rm_work` and a new build both destroy the symbols of the old one. Archive the debug file system of every release that reaches a customer, or keep its package feed behind a `debuginfod` server. Without them, a core dump from the field is nearly worthless.

Release code is optimized, so the debugger shows inlined functions and variables that no longer exist. For one recipe, build with `-Og`:

```bitbake
DEBUG_BUILD:pn-training-hello = "1"
```

## 28.2 Remote debugging with `gdbserver`

GDB is split in two. `gdbserver` is a small program on the target that controls the process: it sets breakpoints, reads memory, and reports events. It knows nothing about symbols. The cross GDB on the host has the symbols, the sources, and the user interface.

```mermaid
sequenceDiagram
    participant D as Developer
    participant G as Cross GDB<br/>(host)
    participant S as gdbserver<br/>(target)
    participant P as Process<br/>(target)
    D->>S: Over SSH: gdbserver :1234 app
    S->>P: Start and stop
    D->>G: gdb app, target remote board:1234
    G->>S: Connect
    Note over G: Loads the symbols of app
    D->>G: break average, continue
    S->>P: Resume
    P-->>S: The loader maps the libraries
    S-->>G: List of libraries
    Note over G: Loads their symbols<br/>from the sysroot
    G->>S: Insert the breakpoint
    P-->>S: Breakpoint reached
    S-->>G: Registers, stop reason
    G-->>D: Source, arguments, prompt
```

*Figure D28.1. A remote debug session.*

Install the server in development images only:

```bitbake
IMAGE_INSTALL:append = " gdbserver"
```

A session needs two terminals:

```bash
# Terminal 1, on the target
gdbserver :1234 /usr/bin/training-hello

# Terminal 2, on the host, with the SDK environment loaded
$GDB ./training-hello
```

```text
(gdb) set sysroot /home/dev/sdk/training/sysroots/cortexa57-oe-linux
(gdb) target remote 192.168.7.2:1234
(gdb) break main
(gdb) continue
```

The file given to GDB on the host is the unstripped one. `set sysroot` tells GDB where to find the shared libraries, and it is the setting that people forget. Without it, GDB downloads the libraries from the target through the connection. This is slow, and the files it gets are stripped, so a backtrace stops at the first library function. A path to the unpacked debug file system works in the same way as the SDK sysroot.

When the sources are not at the path recorded in the binary, map the prefix:

```text
(gdb) set substitute-path /usr/src/debug /work/rootfs-dbg/usr/src/debug
```

Variants that are worth knowing:

| Need | Command |
|---|---|
| Attach to a running service | `gdbserver --attach :1234 $(pidof app)` |
| Keep the server for several sessions | `gdbserver --multi :1234`, then `target extended-remote` |
| No free port, or a firewall | `target remote \| ssh root@board gdbserver --once - /usr/bin/app` |

> **Warning:** `gdbserver` has no authentication. Whoever reaches the port can run any code with the rights of the server. Bind it to `localhost` and use an SSH tunnel outside an isolated network, and never ship it in a product image.

## 28.3 `devtool ide-sdk` with VS Code

The manual session needs a dozen exact paths. `devtool ide-sdk` computes them from the recipe and the image, and writes the configuration of the IDE:

```bitbake
# conf/local.conf
IMAGE_GEN_DEBUGFS = "1"
IMAGE_CLASSES += "image-combined-dbg"
IMAGE_INSTALL:append:pn-training-image = " gdbserver openssh-sftp-server"
```

```bash
# In the build directory
devtool modify --debug-build training-sensor
devtool ide-sdk training-sensor training-image --target root@192.168.7.2
code workspace/sources/training-sensor
```

The first command puts the sources in the workspace and adds `DEBUG_BUILD = "1"` to the append file. The second one builds the image, the sysroots of the recipe, and the cross GDB. It then creates in the source tree:

- For CMake recipes, a `CMakeUserPresets.json` that repeats the exact configuration of the recipe; for Meson recipes, a wrapper script.
- `.vscode/tasks.json`, with a task that installs the program and copies it to the target, and tasks that start `gdbserver`.
- `.vscode/launch.json`, with one debug configuration per executable, including the sysroot and source mappings.

From then on, the edit, build, deploy, and debug loop runs without BitBake. The compiler, the flags, and the dependencies are those of the recipe, so what you test is what the recipe will produce. The debug configuration reads the work directory of the image. With `rm_work`, add `RM_WORK_EXCLUDE += "training-image"`, or the debugger gets no symbols for the libraries.

Run the command again after a change to the dependencies or to the configuration of the recipe.

The command has two modes and two IDE back ends:

| Option | Meaning |
|---|---|
| `--mode modified` (default) | Work on recipes in the `devtool` workspace, with one image |
| `--mode shared` | One toolchain and shared sysroots, for projects without a recipe |
| `--ide code` | Files for VS Code (default if the `code` command is found) |
| `--ide none` | Plain scripts and `gdbinit` files, for a terminal or another editor |

> **Warning:** In the 6.0 branch, the option `--port`, for a target with another SSH port than 22, is broken: with `--ide none`, the command stops with a `TypeError`. Set the port in `~/.ssh/config` instead.

CMake, Meson, and kernel module recipes get full support. For other build systems, the command still configures the remote debugger.

When you finish, commit in the workspace and use `devtool finish` as described in [Chapter 15](../part-03-recipes-packaging/15-patches-devtool.md).

## 28.4 `perf`, `ftrace`, LTTng, eBPF tools, and `strace`

Choose the tool from the question:

| Question | Tool | Package or feature | Cost while active |
|---|---|---|---|
| Which system call fails or blocks? | `strace` | `strace` | High for the traced process |
| Where does the CPU time go? | `perf` | `perf` | Low, by sampling |
| What does the kernel do around this event? | `ftrace` | Kernel option, `trace-cmd` in `meta-oe` | Low to high, by filter |
| How do the kernel and the applications interact over minutes? | LTTng | `lttng-tools`, `lttng-modules`, `lttng-ust` | Low, made for long traces |
| How is this value distributed, live? | `bpftrace` | `bpftrace` in `meta-oe` | Low, computed in the kernel |

Two image features group the OE-Core tools: `tools-debug` installs `gdb`, `gdbserver`, and `strace`; `tools-profile` installs `perf`, LTTng, SystemTap, Valgrind, and others. `tools-profile` is large. In a real product, install only the tool you need.

### perf

```bash
# On the target
perf record -g -p $(pidof app) -- sleep 10
perf report --stdio | head -n 40
```

Call graphs through frame pointers are cheap, but the default flags of most architectures omit the frame pointer. Either build the application with `-fno-omit-frame-pointer`, or record with `--call-graph dwarf`, which copies a part of the stack for each sample and creates much larger files.

`perf` resolves symbols from the file that it finds on the target, which is stripped. Copy `perf.data` to the host, and give the debug file system to a `perf` of the same major version:

```bash
# On the host
perf report --symfs=/work/rootfs-dbg -i perf.data
```

The `perf` recipe compiles the sources of the kernel selected by the machine, so a kernel change also rebuilds `perf`.

### ftrace

`ftrace` is part of the kernel and needs no program on the target. This makes it the tool of choice for a small image, if the tracers are enabled in the kernel configuration:

```bash
# On the target
cd /sys/kernel/tracing
echo irq:irq_handler_entry > set_event
echo 1 > tracing_on; sleep 1; echo 0 > tracing_on
head -n 20 trace
```

The `standard` and `preempt-rt` kernel types of `linux-yocto` already include `features/ftrace/ftrace.scc`. For another kernel, add the options with a configuration fragment ([Chapter 24](../part-05-bsp-boot/24-linux-kernel.md)).

### LTTng and eBPF

LTTng correlates kernel events with tracepoints that you add to your own code. `lttng-modules` is an external module, so it must build against your kernel: a vendor kernel with many changes can break it.

`bpftrace` compiles small programs on the target. Its recipe is in the `meta-python` dynamic layer of `meta-oe`, so both layers must be in `bblayers.conf`. It depends on Clang and LLVM, which cost build time and a lot of space on the target. It also needs type information (BTF) from the kernel. With `linux-yocto`:

```bitbake
KERNEL_DEBUG = "True"
```

This setting enables BTF and requires `pahole-native` for the kernel build. For a device with little storage, consider a program compiled on the host with `libbpf` instead of `bpftrace`.

## 28.5 Core dumps from field devices

A crash in the field cannot be reproduced on demand. Prepare the capture before you ship:

1. **Capture.** With systemd, enable the `coredump` option of its recipe. It stores the dumps in `/var/lib/systemd/coredump`, compressed and with a quota:

   ```bitbake
   # In a distro configuration or an append file for systemd
   PACKAGECONFIG:append:pn-systemd = " coredump"
   ```

   Without systemd, set `kernel.core_pattern` to a path on a persistent partition, and limit the size yourself.

2. **Limit.** Set `MaxUse=` and `ExternalSizeMax=` in `coredump.conf`. A service that crashes in a loop must not wear out the flash.

3. **Identify.** Send the version of the image with the dump: the content of `/etc/os-release` or `/etc/buildinfo`.

4. **Analyze.** On the host, open the dump with the debug file system of exactly this version:

   ```bash
   $GDB -ex "set sysroot /archive/3.2.1/rootfs-dbg" \
        -ex "thread apply all backtrace" \
        /archive/3.2.1/rootfs-dbg/usr/bin/app core.1234
   ```

A dump contains the memory of the process: keys, passwords, and personal data. Encrypt it in transport, restrict who can read it, and ask your legal department before you collect dumps from customers.

Sometimes a dump is too large to send. The distro feature `minidebuginfo` keeps a compressed table of function names in each binary, and builds systemd with core dump support. The device can then log a readable backtrace by itself, with function names but without line numbers.

```bitbake
DISTRO_FEATURES:append = " minidebuginfo"
```

If the backtrace shows only `??`, the build IDs do not match. Compare them before you suspect anything else:

```bash
$READELF -n /archive/3.2.1/rootfs-dbg/usr/bin/app | grep "Build ID"
```

## 28.6 Debugging the build itself: logs, `devshell`, and `pydevshell`

When a task fails, BitBake prints the path of its log. The directory of this log, `${WORKDIR}/temp/`, holds everything needed to understand the task:

| File | Content |
|---|---|
| `log.do_compile` | Output of the last run (link to `log.do_compile.<pid>`) |
| `run.do_compile` | The exact script or Python code, with all variables expanded |
| `log.task_order` | The tasks in the order they ran, with their process IDs |

Read `run.do_compile` before you guess: it shows the real compiler flags and the effect of each append. To run it again, use the environment of the task and not your own shell:

```bash
# Open a shell in ${S}, with the variables and the PATH of the recipe
bitbake -c devshell training-hello
../temp/run.do_compile
```

`devshell` runs after `do_patch`, so the sources are ready. It opens a terminal window or a `tmux` or `screen` pane, chosen by `OE_TERMINAL`. The correct compiler is in `$CC`, and `make` receives nothing by default: take the arguments from `run.do_compile`.

For Python code, `pydevshell` opens an interpreter in which `d` is the datastore of the recipe:

```bash
bitbake -c pydevshell training-hello
```

```text
pydevshell> d.getVar("CFLAGS")
pydevshell> d.getVar("CFLAGS", False)
pydevshell> d.varhistory.variable("CFLAGS")
```

The second call returns the value before expansion. The last one returns the history of the variable: which file and line set it. `bitbake-getvar -r training-hello CFLAGS` prints the same information without a shell.

Two habits save time:

- Do not fix the work directory. The next build deletes it. Use `devtool modify`, or put the change in the recipe.
- With `INHERIT += "rm_work"`, the work directory disappears after a successful build. Exclude the recipe you study: `RM_WORK_EXCLUDE += "training-hello"`.

A failure that appears in only one build out of ten is usually a missing dependency between Makefile targets. Confirm it with `PARALLEL_MAKE:pn-<recipe> = "-j1"`, then fix the Makefile rather than keeping the setting.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `warning: Could not load shared library symbols` | No `set sysroot`, or a sysroot from another build | Point it to the SDK or to the debug file system of the same image |
| Breakpoints stay pending or stop at a wrong line | The binary on the target is not the one that GDB has loaded | Compare the build IDs, and deploy again |
| `Remote connection closed` or `Connection refused` | The program ended, or the port is not reachable | Start `gdbserver` again, and check the firewall or the QEMU port forwarding |
| `perf report` shows only addresses | Stripped binaries on the target | Use `--symfs` on the host |
| `Devshell usage disabled with OE_TERMINAL` | `OE_TERMINAL = "none"` in the configuration | Set it to `auto`, `tmux`, or `screen` |
| No core file | Size limit of 0, or a read-only target directory | Check `ulimit -c` and `/proc/sys/kernel/core_pattern` |

## Summary

- Symbols and sources go to separate packages. The build ID connects a binary to them, and only an exact match works.
- Generate a debug file system for each image, and archive it with the release.
- In a remote session, the target runs `gdbserver` and the host has all the knowledge. `set sysroot` is the key setting.
- `devtool ide-sdk` writes this configuration for you, and removes BitBake from the inner loop.
- Choose the tracing tool from the question, and check what it needs in the kernel.
- Read `run.do_<task>` and `log.do_<task>` first when a task fails.

Practice with [Lab 12](../../labs/lab-12-sdk-debug/README.md).

## Review questions

1. GDB prints a correct backtrace inside your program, but only `??` for the library functions. Which setting is probably missing, and what is GDB using instead?
2. Why does a debug file system created today not help with a core dump from an image built three months ago, even if the sources are the same?
3. What does `devtool ide-sdk` do that `devtool build` followed by `devtool deploy-target` does not?
4. You need to know why a 2 ms deadline is missed once an hour. Which tool do you start with, and why not `strace`?
5. A task fails in BitBake, but the same command works in your terminal. Name two differences between the environments, and the file that shows them.
6. Which information must a device send with a core dump, and why must the dump be handled as sensitive data?
