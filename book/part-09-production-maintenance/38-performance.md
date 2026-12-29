# Chapter 38. Build and target performance

Performance work fails when it starts with a setting instead of a measurement. This chapter gives the tools and the order of work for four targets: build time, boot time, image size, and real-time latency.

## Objectives

After this chapter, you can:

- Find the tasks that decide the duration of a build.
- Tune parallelism without exhausting the memory of the build host.
- Reduce the boot time stage by stage, and prove each gain.
- Find what fills an image, and remove it at the right level.
- Choose and validate a real-time kernel.

## 38.1 Measuring first: `buildstats` and `pybootchartgui`

The `buildstats` class records the time, CPU, and I/O of each task. OE-Core enables it by default through `INHERIT_DISTRO`. The data of each build goes to `tmp/buildstats/<date>/`, with one directory for each recipe and one file for each task.

```bash
# In the build directory; OE is the path to openembedded-core
OE=../layers/openembedded-core

# Tasks of the latest build that lasted more than 60 s, longest at the end
$OE/scripts/buildstats-summary --sort duration --shortest 60

# Compare two builds, by wall clock time
$OE/scripts/buildstats-diff --diff-attr walltime \
    tmp/buildstats/20261201090000 tmp/buildstats/20261202090000

# Draw the build as a Gantt chart
$OE/scripts/pybootchartgui/pybootchartgui.py -f svg -o build-chart.svg \
    tmp/buildstats/20261202090000
```

`pybootchartgui` needs the Python bindings of Cairo on the host. The chart has one bar for each task and a graph of the CPU and disk activity. Look for three patterns:

| Pattern | Meaning | Action |
|---|---|---|
| CPU at 100% all the time | The host is the limit | More cores, or fewer tasks through better caching |
| Long periods with one or two bars | A serial chain, often `do_compile` of LLVM, Rust, or the kernel | Restore it from shared state, or remove the dependency |
| Low CPU, high I/O wait | The disk is the limit | Faster storage, more RAM for the page cache |

Keep the buildstats of your nightly builds. A regression in build time then has a date, and `buildstats-diff` names the task.

## 38.2 Build tuning: parallelism, memory pressure, storage, and cache hit rate

Work in this order. The first item gives more than all the others together.

**1. Cache hit rate.** The fastest task is the one that does not run. Read the "Sstate summary" line at the start of each build. If it reports a low match on a machine that should reuse the cache, stop here and apply [Section 9.7](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md).

**2. Unneeded work.** Remove recipes that nobody uses. A single dependency can pull in LLVM, Rust, or a graphics stack. `bitbake -g` shows why a recipe is built, and `DISTRO_FEATURES_OPTED_OUT` or `PACKAGECONFIG` often removes the reason.

**3. Parallelism.** Two variables multiply each other:

- `BB_NUMBER_THREADS` is the number of tasks that BitBake runs at the same time.
- `PARALLEL_MAKE` is the number of jobs inside one compile task.

Both default to the number of CPU threads. On a host with 32 threads, 32 compile tasks can start 32 jobs each. Most of the time few heavy tasks run together, but the worst case exists: several C++ or Rust compilers, each with gigabytes of memory, until the kernel kills one.

**4. Pressure-based limits.** Instead of low fixed values, keep the defaults and tell BitBake to stop launching tasks when the host is saturated. It reads the pressure stall information of Linux in `/proc/pressure/`:

```bitbake
# conf/site.conf of a shared build host
BB_PRESSURE_MAX_CPU = "20000"
BB_PRESSURE_MAX_IO = "20000"
BB_LOADFACTOR_MAX = "1.5"

# Compression tools take a share of the RAM by default
XZ_MEMLIMIT = "5%"
XZ_THREADS = "8"
ZSTD_THREADS = "8"
```

These are the values that the project uses on its own Autobuilder, in the fragment `core/yocto-autobuilder/autobuilder-resource-constraints`. Treat them as a starting point. `BB_PRESSURE_MAX_MEMORY` also exists, but its useful threshold depends strongly on the host. [Section 7.6](../part-02-bitbake-internals/07-execution-engine.md) explains the units.

**5. Memory-hungry recipes.** If one recipe exhausts the memory, limit this recipe only:

```bitbake
PARALLEL_MAKE:pn-clang = "-j 8"
```

`PARALLEL_MAKE` does not enter the task signatures, so this setting causes no rebuild.

**6. Storage.** Put `TMPDIR` on a local NVMe disk. Never put it on NFS: BitBake refuses it. `INHERIT += "rm_work"` deletes the work directories as soon as they are not needed. It divides the disk usage, but it removes the files that you need for debugging, so use it on CI and not on developer machines.

## 38.3 Boot time reduction: firmware, kernel, and user space

Define the end of the boot first. "The login prompt appears" is rarely the requirement. "The CAN gateway answers its first frame" or "the camera shows a picture" is. Then measure each stage with a clock that the target does not control, such as a serial console with time stamps on the host or a GPIO on a logic analyzer.

```mermaid
flowchart TD
    A["Define the final event:<br/>first frame, first picture"] --> B["Measure each stage<br/>from the outside"]
    B --> C{{"Longest stage?"}}
    C -->|Firmware and U-Boot| D["Delays, probes, image size,<br/>storage speed"]
    C -->|Kernel| E["initcall_debug, console output,<br/>built-in drivers"]
    C -->|User space| F["systemd-analyze<br/>critical-chain and plot"]
    D --> G["Change one thing"]
    E --> G
    F --> G
    G --> H["Measure 10 boots,<br/>compare the median"]
    H --> I{{"Target reached?"}}
    I -->|No| C
    I -->|Yes| J["Add the measurement<br/>to the CI tests"]
```

*Figure D38.1. Boot time optimization method.*

**Firmware.** Check the boot delay of U-Boot, the scan of USB and network, and the reads from storage. Loading a 30 MB kernel at 40 MB/s costs 0.75 s: size and bus speed matter more than any clever option. With falcon mode, the SPL loads the kernel directly and skips the main U-Boot. It also skips its features, so check your update and recovery scenarios first.

**Kernel.** Add these arguments for a measurement, and remove them after it:

```text
initcall_debug printk.time=1 loglevel=8 log_buf_len=4M
```

Then list the slowest initializations on the target:

```bash
dmesg | grep "initcall.*after" | sed 's/.*initcall \(.*\) returned.* after \([0-9]*\) usecs.*/\2 \1/' | sort -n | tail
```

Typical gains: `quiet` on the console, because a UART at 115200 baud sends about 11 characters per millisecond; drivers as modules when the final event does not need them; and no initramfs when the root device is simple.

**User space.** The package `systemd-analyze` contains the tool. Add it to the development image.

```bash
systemd-analyze                          # Kernel and user space totals
systemd-analyze critical-chain acme-agent.service
systemd-analyze plot > /tmp/boot.svg     # Full chart
```

`critical-chain` is the useful view: a slow service outside the chain does not delay your application. `systemd-analyze blame` misleads for this reason. Common causes in the chain are `network-online.target`, a first-boot script that runs at each boot, and `udev` waiting for all devices. For an application that must start early, use `DefaultDependencies=no` in its unit, and declare only what it needs.

![Two stacked timelines of the boot: nine seconds before the optimization, three seconds after it](../../illustrations/i38.1-boot-timeline.svg)

*Figure I38.1. Boot timeline before and after optimization.*

> **Warning:** Security has a price in this budget. Signature checks, `dm-verity`, and encrypted storage add time to each stage. Decide on them before you optimize ([Chapter 36](../part-08-security-compliance/36-verified-boot.md)).

## 38.4 Footprint reduction: kernel, libraries, and `PACKAGECONFIG`

Find what fills the image. The `buildhistory` class writes the list for each image build:

```bitbake
INHERIT += "buildhistory"
BUILDHISTORY_COMMIT = "1"
```

```bash
# Largest packages of the image, in KiB
find buildhistory/images -name installed-package-sizes.txt -exec head -n 15 {} +

# Why is this package installed? Search the graph of runtime dependencies
grep '"python3-core"' $(find buildhistory/images -name depends.dot)
```

Then act at the highest level that solves the problem:

| Level | Action | Example |
|---|---|---|
| Image | Do not install it | Remove a package group, set `IMAGE_LINGUAS = ""` |
| Distro | Remove a feature for all recipes | `DISTRO_FEATURES_OPTED_OUT += "x11"` |
| Recipe | Remove an option | `PACKAGECONFIG:remove:pn-curl = "ldap"` |
| Dependencies | Refuse the optional packages | `BAD_RECOMMENDATIONS += "udev-hwdb"` |
| Compiler | Optimize for size | `FULL_OPTIMIZATION = "-Os ${DEBUG_LEVELFLAG}"` |
| C library | Use another one | `TCLIBC = "musl"` |
| File system | Compress it | SquashFS or EROFS, read-only |

To see the options of a recipe and their defaults:

```bash
bitbake-getvar -r curl PACKAGECONFIG
$OE/scripts/contrib/list-packageconfig-flags.py
```

Three warnings. The compiler and C library rows affect everything: they rebuild the target packages, and `-Os` or `musl` need a new validation of performance and behavior. `NO_RECOMMENDATIONS = "1"` also removes the kernel modules that packages only recommend. And a compressed read-only file system often solves the problem alone, with less risk than a month of manual reduction.

For the kernel, `scripts/tiny/ksize.py` reports the size of each built-in subsystem from the kernel build directory, and `scripts/tiny/dirsize.py` does the same for a root filesystem. For very small systems, study the distro `poky-tiny` in `meta-yocto`: it combines `musl`, `-Os`, a BusyBox init, and `DISTRO_FEATURES_OPTED_OUT = "*"`.

## 38.5 Real-time kernels: selection and validation

First, write down the requirement as a number: "the control loop starts within 200 µs of the timer, always". Then select the simplest option that meets it:

| Option | Worst-case latency | Cost |
|---|---|---|
| Standard kernel with `SCHED_FIFO` threads | Not bounded; milliseconds under load | None |
| `PREEMPT_RT` kernel | Tens to hundreds of microseconds, depending on the SoC | Some throughput, and a validation effort |
| Microcontroller core with an RTOS | Microseconds | Second firmware, inter-core communication ([Section 22.3](../part-04-layers-distro-machine-image/22-configuration-at-scale.md)) |

`PREEMPT_RT` is part of the mainline kernel since version 6.12 for the main architectures, so the 6.18 kernel of Wrynose needs no external patch for this option. OE-Core provides a prepared kernel recipe, with its own branch and configuration:

```bitbake
# Machine or distro configuration
PREFERRED_PROVIDER_virtual/kernel = "linux-yocto-rt"
```

```bash
bitbake core-image-rt      # core-image-minimal with rt-tests and hwlatdetect
```

For a custom kernel recipe, enable `CONFIG_PREEMPT_RT` with a configuration fragment ([Chapter 24](../part-05-bsp-boot/24-linux-kernel.md)). Check that a vendor kernel supports it: vendor drivers often disable interrupts for too long.

Validation is the real work:

```bash
# Is it a real-time kernel?
uname -v                      # Must contain PREEMPT_RT

# Latency of the hardware and firmware alone, for example from SMIs
hwlatdetect --duration=600

# Latency of a timer on each CPU, with locked memory
cyclictest --mlockall --smp --priority=80 --interval=200 --histogram=400 --duration=24h
```

A run without load proves nothing. Load the CPU, memory, storage, and network at the same time, at the highest temperature that you specify, for at least a day. Look at the maximum, not at the average. Then test your application, because a page fault, a debug print, or a lock shared with a low-priority thread costs more than the kernel does. QEMU results have no value for latency.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| Compiler killed during the build | Too many heavy tasks in parallel | Set the pressure limits, and `PARALLEL_MAKE` for the recipe |
| A faster machine does not shorten the build | A serial chain of tasks, or slow storage | Read the chart of `pybootchartgui` |
| Boot time grows slowly with each release | No measurement in CI | Add a boot time limit to `testimage` |
| The image shrinks, then a feature is missing | `NO_RECOMMENDATIONS` or a removed feature | Install the needed packages explicitly |
| Good `cyclictest` result, missed deadlines | Test without load, or faults in the application | Repeat under load, lock the memory, trace with `ftrace` |

## Summary

- `buildstats` is already enabled. Read it before you change a setting.
- The cache hit rate dominates the build time. Pressure limits protect the host better than low thread counts.
- Optimize the boot from the longest stage, one change at a time, up to a defined final event.
- Reduce the footprint from the image level down. Compiler and C library changes come last.
- Real time is a validated maximum under load, not a kernel option.

This chapter has no lab of its own. Apply Sections 38.1 and 38.2 to the build directory of [Lab 1](../../labs/lab-01-first-build/README.md).

## Review questions

1. A build takes two hours on a new 64-thread server, the same as on the old 16-thread one. What do you look at first, and which two causes do you expect?
2. Why are pressure limits a better protection than `BB_NUMBER_THREADS = "4"` on a shared host?
3. `systemd-analyze blame` shows a service that takes 4 s, but your application starts early anyway. Why is this possible, and which command shows the truth?
4. You must remove 20 MB from an image. Why do you start with `installed-package-sizes.txt` and not with `-Os`?
5. A supplier reports a maximum latency of 60 µs with `cyclictest`. Which three questions do you ask before you accept this number?
