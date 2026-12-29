# Chapter 3. Host setup and first build

This chapter goes from a bare Linux host to a login prompt in QEMU. It covers the host requirements, the current setup tool and its alternatives, build containers, and the messages that BitBake prints.

## Objectives

After this chapter, you can:

- Prepare a build host, and recognize the messages of an unsuitable one.
- Create, inspect, and update a build setup with `bitbake-setup`.
- Pin the revisions of all layers with the tool of your choice.
- Build and boot an image for `qemuarm64`, and read the console output.

## 3.1 Host requirements: supported distributions, disk, RAM, locale, and user namespaces

| Item | Requirement for 6.0 | What happens otherwise |
|---|---|---|
| Distribution | One that the release was tested on, such as Ubuntu 22.04 to 26.04, Debian 11 to 13, or Fedora 42 and 43 | A warning at each build. The build can work |
| Disk | 140 GB free for a build from source | The build stops near the limit |
| RAM | 32 GB | Compilers killed by the kernel, unless you reduce the parallelism |
| Tools | Git 2.22, tar 1.28, Python 3.9, GNU make 4.0, GCC 10.1 | An error at startup, for most of them |
| Locale | `en_US.UTF-8` | An error at startup |
| User namespaces | Usable by a normal user | An error at startup with the AppArmor restriction. If the kernel or a container refuses them completely, the tasks run with network access |
| File system | Local, case-sensitive, with long file names | An error at startup |

The first requirement does not mean that the target contains anything from the host. It means that the native tools, which are compiled on your machine, were tested with this compiler and this C library. The numbers for disk and RAM grew in 5.3, mainly because LLVM is now part of many builds. With a good shared state mirror, a small image fits in much less.

On Ubuntu and Debian:

```bash
sudo apt-get install build-essential chrpath cpio debianutils diffstat file gawk gcc \
    git iputils-ping libacl1 libcrypt-dev locales python3 python3-git python3-jinja2 \
    python3-pexpect python3-pip python3-subunit socat texinfo unzip wget xz-utils zstd
sudo dpkg-reconfigure locales      # Select en_US.UTF-8
```

Add `python3-websockets` if you use a hash equivalence server over WebSocket, as with the public cache.

**User namespaces** deserve an explanation. BitBake runs most tasks without network access, so that no recipe can download something behind your back. It does this by placing the task in its own network namespace, which a normal user can only create inside a user namespace. Two failures exist, and they look very different:

- **The system refuses to create the namespace**, for example in a container with a strict security profile. BitBake writes only a debug message, and runs the task **with** network access. The build works, but a recipe that downloads files in `do_compile` is not detected.
- **AppArmor lets BitBake create the namespace, then blocks its configuration.** This is the case of Ubuntu 24.04. OE-Core tests it at startup, and stops:

```text
ERROR: User namespaces are not usable by BitBake, possibly due to AppArmor.
```

Ubuntu introduced the restriction in 23.10 and enabled it by default in 24.04. The narrow solution is an AppArmor profile that allows namespaces for the BitBake program only:

```text
# /etc/apparmor.d/bitbake: adapt the path to your setups
abi <abi/4.0>,
include <tunables/global>

profile bitbake /**/bitbake/bin/bitbake flags=(unconfined) {
        userns,
}
```

Load it with `sudo apparmor_parser -r /etc/apparmor.d/bitbake`. The wide solution, `sudo sysctl kernel.apparmor_restrict_unprivileged_userns=0`, removes the restriction for every program on the machine. Accept it on a dedicated builder, not on a laptop.

> **Warning:** Never build as `root`. BitBake refuses it, for a good reason: an error in a `do_install` task could write to the host instead of the target tree.

## 3.2 Setup with `bitbake-setup`: configurations, sources, and `init`, `status`, and `update`

A build needs several repositories at matching revisions, a `bblayers.conf`, and a first configuration. `bitbake-setup` creates all this from one JSON file. It is part of BitBake, so you can run it from a clone, or install it with `pip`:

```bash
# In a directory with enough free space
git clone -b 2.18 https://git.openembedded.org/bitbake
./bitbake/bin/bitbake-setup list
./bitbake/bin/bitbake-setup init
```

Without other arguments, `init` asks for the configuration, the machine, the distro, and the directory name. In a script, give the answers:

```bash
./bitbake/bin/bitbake-setup init --non-interactive \
    oe-nodistro-wrynose nodistro machine/qemuarm64
```

The words to know:

| Term | Meaning |
|---|---|
| Top directory | Holds all setups, the common `site.conf`, and the caches. Default: `bitbake-builds/` in the current directory |
| Setup | One combination of sources and configuration, in its own directory |
| Configuration | A JSON file that names the sources and the choices |
| Registry | A Git repository or a directory of configurations. The default one describes OE-Core and Poky |

A setup contains `layers/` with the clones, `build/` with the build directory, and `config/`. The last one is a small Git repository where the tool records what it did, including the exact revision of each source in `sources-fixed-revisions.json`.

An extract of a configuration for a product:

```json
{
    "description": "Acme gateway, release 2",
    "version": "1.0",
    "sources": {
        "bitbake": {
            "git-remote": {
                "uri": "https://git.openembedded.org/bitbake",
                "branch": "2.18", "rev": "yocto-6.0.5"
            }
        },
        "openembedded-core": {
            "git-remote": {
                "uri": "https://git.openembedded.org/openembedded-core",
                "branch": "wrynose", "rev": "yocto-6.0.5"
            }
        }
    },
    "bitbake-setup": {
        "configurations": [
            {
                "name": "gateway",
                "description": "Gateway for qemuarm64",
                "bb-layers": ["openembedded-core/meta"],
                "oe-fragments": ["machine/qemuarm64"]
            }
        ]
    }
}
```

`rev` can be a branch, a tag, or a commit. With a branch, the setup moves when you update it. With a tag or a commit, it does not. `init` accepts the path of such a file, or its HTTPS address, instead of a name from the registry. [Section 18.5](../part-04-layers-distro-machine-image/18-distro-configuration.md) shows how to publish one for a team.

Two commands follow the life of a setup:

```bash
# With the build environment loaded, or with --setup-dir <path>
bitbake-setup status     # What changed in the configuration and in the sources?
bitbake-setup update     # Apply it
```

`update` does not throw away your work: it keeps local commits and changes in the layers, and it asks before it modifies the files of `conf/`. For active work on a layer, use your own clone instead, with `init -L <source> <path>`.

`bitbake-setup settings` stores preferences, such as the location of the top directory (`top-dir-prefix`).

## 3.3 Alternatives: manual clones, `kas`, `repo`, and Git submodules

`bitbake-setup` is recent. Many products use another tool, and all of them do the same two jobs: check out the sources at known revisions, and generate a configuration.

| Tool | Sources | Configuration | Good when |
|---|---|---|---|
| `bitbake-setup` | JSON | Fragments and layer list | You start a project on 5.3 or later |
| Manual clones | Your script | Your script or a template | You learn, or you debug the setup itself |
| `kas` | YAML, with includes and a lock file | Generates `local.conf` and `bblayers.conf` | You want one file for each variant, builds in a container, and CI jobs |
| `repo` | XML manifest | None, a script is needed | Your vendor delivers its BSP this way |
| Git submodules | The superproject | None | Few layers, and a team that knows submodules |

The manual method shows what the tools hide:

```bash
# In an empty directory
git clone -b yocto-6.0.5 https://git.openembedded.org/bitbake layers/bitbake
git clone -b yocto-6.0.5 https://git.openembedded.org/openembedded-core \
    layers/openembedded-core
. layers/openembedded-core/oe-init-build-env build
echo 'MACHINE = "qemuarm64"' >> conf/local.conf
```

`oe-init-build-env` looks for BitBake next to OE-Core, puts it in `PATH`, creates `build/conf/` from a template when it does not exist, and changes to the build directory. You must source it, not execute it, because it changes your current shell.

The same setup with `kas`:

```yaml
# acme.yml, used with: kas build acme.yml
header:
  version: 14
distro: nodistro
machine: qemuarm64
target: core-image-minimal
repos:
  bitbake:
    url: https://git.openembedded.org/bitbake
    tag: yocto-6.0.5
    layers:
      .: disabled        # Not a layer
  openembedded-core:
    url: https://git.openembedded.org/openembedded-core
    tag: yocto-6.0.5
    layers:
      meta:
```

`kas` warns that a tag alone can move. For a release, add the `commit` next to the `tag`, or run `kas lock`, which writes the commits to a lock file.

Whatever the tool, two rules make a release reproducible: every source has a commit or a tag, never only a branch, and the file that lists them is under version control.

## 3.4 Containerized build hosts, and why `buildtools-extended` exists

A container solves two problems: all developers and CI jobs have the same host, and a laptop can run a distribution that the release does not support. A usable image is short:

```text
FROM debian:13
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential chrpath cpio debianutils diffstat file gawk git \
    iputils-ping libacl1 libcrypt-dev locales python3 python3-git python3-jinja2 \
    python3-pexpect python3-subunit python3-websockets socat texinfo unzip \
    wget xz-utils zstd ca-certificates \
 && sed -i 's/# en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen && locale-gen \
 && useradd -m -u 1000 builder
ENV LANG=en_US.UTF-8
USER builder
```

Four points decide whether it works well:

- **User ID.** The user in the container must own the mounted directories. Use the ID of the host user.
- **Paths.** Mount the build directory at the same path as on the host. `tmp/` contains absolute paths, and BitBake stops when the location changes.
- **Caches.** Mount `DL_DIR` and `SSTATE_DIR` from outside. A cache inside the container disappears with it.
- **User namespaces.** The security profile of the container engine must allow them. Otherwise the tasks silently keep their network access. Test with `unshare --user --net true`.

`kas-container` applies the first three points for you, with a maintained image.

**`buildtools`** answers a different case: a machine that you cannot change, such as a corporate server with an old distribution. It is a relocatable archive of host tools, built with OpenEmbedded itself. The basic archive contains Git, tar, Python, and a few others. `buildtools-extended` adds a compiler, for hosts where GCC is older than 10.1. Nothing is installed in the system:

```bash
# With the build environment loaded
bitbake-setup install-buildtools
. ../buildtools/environment-setup-x86_64-pokysdk-linux
```

In a manual setup, `scripts/install-buildtools` of OE-Core does the same. Source the environment file before you start BitBake, in every shell. If a BitBake server is already running, stop it with `bitbake -m`: it keeps the old environment.

## 3.5 First image for `qemuarm64`, then boot with `runqemu`

```bash
# In the top directory
. oe-nodistro-wrynose/build/init-build-env

bitbake-config-build enable-fragment core/yocto/sstate-mirror-cdn
bitbake-config-build enable-fragment core/yocto/root-login-with-empty-password

bitbake core-image-minimal
runqemu nographic slirp snapshot
```

The first fragment uses the public shared state of the project, which turns hours into minutes on a good connection. The second is needed since OE-Core images disable the root login by default. Never use it in a product. The option `snapshot` is necessary because the image is compressed (`ext4.zst`). `runqemu` starts a temporary copy, so the changes that you make on the target are lost when it stops.

```mermaid
sequenceDiagram
    actor U as Engineer
    participant BS as bitbake-setup
    participant G as Git servers
    participant B as BitBake
    participant C as sstate mirror
    participant Q as runqemu and QEMU
    U->>BS: init oe-nodistro-wrynose
    BS->>G: Clone bitbake, openembedded-core, yocto-docs
    G-->>BS: layers/
    BS->>BS: Write build/conf and config/
    U->>U: Source build/init-build-env
    U->>B: bitbake core-image-minimal
    B->>B: Parse the recipes, build the task graph
    B->>C: Which objects exist?
    C-->>B: Objects to restore
    B->>G: Fetch the sources of the missing ones
    B->>B: Compile, package, assemble the image
    B-->>U: tmp/deploy/images/qemuarm64/
    U->>Q: runqemu nographic slirp snapshot
    Q-->>U: Login prompt
```

*Figure D3.1. From `bitbake-setup init` to a booted QEMU target.*

`runqemu` reads `<image>.qemuboot.conf` in the deploy directory. Do not add the machine name on the command line: `runqemu qemuarm64` sets `MACHINE` in the environment of BitBake, which refuses it when a `machine/` fragment is enabled. The machine configuration generated this file, so `runqemu` knows the processor, the memory, the kernel, and the disk interface. Useful arguments:

| Argument | Effect |
|---|---|
| `nographic` | Serial console in the terminal, no window |
| `slirp` | User-mode network, without `sudo`. The target reaches the host, and port 2222 of the host leads to SSH on the target |
| `snapshot` | Changes to the disk are lost at the end. Mandatory for a compressed image, which is the default of the QEMU machines in 6.0 (`ext4.zst`) |
| `kvm` | Hardware acceleration, when the target architecture is the one of the host |
| `qemuparams="-m 1024"` | Extra arguments for QEMU |

QEMU itself comes from the build (`qemu-system-native`), not from your distribution. To leave a blocked console, type `Ctrl-A`, then `X`.

What does QEMU prove? User space, services, and packages behave as on hardware. The bootloader, the drivers, and all timings do not.

## 3.6 Reading the BitBake console output

A real build of a small image on a new build directory, with the public cache, starts like this:

```text
Build Configuration:
BB_VERSION           = "2.18.0"
BUILD_SYS            = "x86_64-linux"
NATIVELSBSTRING      = "ubuntu-24.04"
TARGET_SYS           = "aarch64-oe-linux"
MACHINE              = "qemuarm64"
SDKMACHINE           = "x86_64"
DISTRO               = "nodistro"
DISTRO_VERSION       = "nodistro.0"
TUNE_FEATURES        = "aarch64 crc cortexa57"
meta                 = "wrynose:85c7220a16f59fa95e741509a02da084691b2e51"
meta-training        = "<unknown>:<unknown>"

NOTE: Initial setup loop took: 157.8508505821228
Sstate summary: Wanted 3195 Local 0 Mirrors 1548 Missed 1647 Current 0 (48% match, 0% complete)
NOTE: Executing Tasks
```

**Build configuration.** Check it at each build: the machine, the distro, and the revision of each layer. It is the first thing to copy into a bug report. `<unknown>` means that the layer is not in a Git repository, so nobody can reproduce this build.

**Sstate summary.** This line predicts the duration:

| Field | Meaning |
|---|---|
| Wanted | Reusable objects that this build looked for |
| Local | Found in `SSTATE_DIR` |
| Mirrors | Found on a mirror, to download |
| Missed | Not found: these tasks run |
| Current | Already valid in `tmp/` |
| match | Found, compared with wanted |
| complete | Found or current, compared with everything |

In the example, half of the objects were missing: the build compiled for a long time. With a warm cache, the same line announces a build of a few minutes:

```text
Sstate summary: Wanted 2751 Local 2743 Mirrors 1 Missed 7 Current 0 (99% match, 0% complete)
```

If you repeat the command after a success, "Current" holds most of the objects, and "complete" is close to 100%.

**Running tasks.** During the build, the console shows one line for each active task, with its duration. Two passes follow each other: "setscene" tasks restore objects, and normal tasks build the rest. A long silence with one task is normal for LLVM, GCC, or the kernel.

**The end.** On success, the last lines give the count. Here, `core-image-minimal` came mostly from the cache:

```text
NOTE: Tasks Summary: Attempted 5454 tasks of which 5114 didn't need to be rerun and all succeeded.
```

On a failure, read from the top of the error, not from the bottom. The first error names the task, and gives the path of its log:

```text
ERROR: acme-agent-2.3.0-r0 do_compile: ...
ERROR: Logfile of failure stored in: .../tmp/work/.../acme-agent/2.3.0/temp/log.do_compile.12345
```

Then follow three rules:

- **One failure can print many lines.** Look for the first compiler error in the log. The rest is often a consequence.
- **`-k` continues** with all tasks that do not depend on the failed one. Use it for a night build, to see every problem in the morning.
- **Warnings count.** The summary gives their number. Keep it at zero, or the one that matters stays invisible.

The complete output is in `tmp/log/cooker/<machine>/console-latest.log`.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `User namespaces are not usable by BitBake` | AppArmor restriction | Add the profile of Section 3.1 |
| `Your system needs to support the en_US.UTF-8 locale` | Locale not generated | `sudo dpkg-reconfigure locales` |
| `WARNING: Host distribution "..." has not been validated` | Distribution not in the tested list | Use a container, or accept the risk |
| Fetch failures behind a proxy | Proxy not set for Git, wget, and Python | Set the proxy in the environment and in `site.conf`, or use a source mirror |
| `A builtin fragment 'machine/...' is used while MACHINE has already got an assignment` | `MACHINE` set in `local.conf`, in the environment, or by `runqemu <machine>`, which conflicts with the fragment | Use only the fragment, and start `runqemu` without the machine name |
| `runqemu` asks for a password | It creates a TAP network interface | Add `slirp` |
| `.zst images are only supported with snapshot mode` | The default image is compressed | Add `snapshot`, or add `ext4` to `IMAGE_FSTYPES` |
| `Login incorrect` for `root` without password | Root login disabled by default | Enable the fragment for development, then rebuild the image |
| A compiler is killed without error message | Memory exhausted | Reduce `BB_NUMBER_THREADS` and `PARALLEL_MAKE` ([Section 38.2](../part-09-production-maintenance/38-performance.md#382-build-tuning-parallelism-memory-pressure-storage-and-cache-hit-rate)) |

## Summary

- Check the locale, the user namespaces, the disk, and the RAM before the first build.
- `bitbake-setup` creates the sources and the configuration from one file, and records the exact revisions.
- With any setup tool, pin each source, and keep the list under version control.
- Containers give all builders the same host. `buildtools` helps when you cannot change the host.
- In the console, the "Sstate summary" line tells you how long you will wait.

Practice with [Lab 1](../../labs/lab-01-first-build/README.md).

## Review questions

1. Why does the version of the host distribution matter, if the target is cross-compiled?
2. Two developers run `bitbake-setup init` with the same configuration, one month apart, and get different images. Explain, and give the correction.
3. A build works in a container on a laptop, but fails on the CI server with `TMPDIR has changed location`. What is different?
4. When do you need `buildtools-extended` instead of `buildtools`?
5. The console shows `Wanted 850 Local 0 Mirrors 12 Missed 838`. What do you expect from this build, and what do you check?
