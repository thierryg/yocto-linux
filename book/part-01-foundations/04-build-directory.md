# Chapter 4. Anatomy of a build directory

Everything that BitBake reads locally and everything that it writes lives under one directory. This chapter maps the directory, gives the variable behind each path, and says what you can delete and at what price.

## Objectives

After this chapter, you can:

- Select the right configuration file for a local, host, or CI setting.
- Go directly to the sources, the logs, and the packages of a recipe.
- Place the caches so that all builds share them.
- Free disk space without losing hours of work.

## 4.1 `conf/`: `local.conf`, `bblayers.conf`, `site.conf`, and `auto.conf`

BitBake finds the layers first, in `conf/bblayers.conf`. Then `bitbake.conf`, in OE-Core, includes the other files in this order:

| Order | File | Written by | Use it for |
|---|---|---|---|
| 1 | `conf/site.conf` | You, once for each host | Cache paths, proxies, and parallelism limits |
| 2 | `conf/auto.conf` | A CI script | Values that a job generates |
| 3 | `conf/toolcfg.conf` | `bitbake-config-build` | The list of enabled fragments |
| 4 | `conf/local.conf` | You | Personal and temporary settings |
| 5 | Fragments, then machine and distro files | Layers | Product configuration |

The order matters for the operators. All these files are read before the machine and the distro. A `?=` in the distro is therefore a default that `local.conf` can replace, while a plain `=` in the distro wins over `local.conf`. [Chapter 5](../part-02-bitbake-internals/05-metadata-language.md) explains the operators.

With `bitbake-setup`, `site.conf` is a symbolic link to one file for all setups of the top directory. `local.conf` is almost empty, and the machine comes from a built-in fragment:

```bitbake
# conf/toolcfg.conf, managed by bitbake-config-build: do not edit by hand
OE_FRAGMENTS += "machine/qemuarm64 core/yocto/root-login-with-empty-password"
```

> **Warning:** Nothing that the product needs may stay in `local.conf`. The file is not under version control, so the CI and your colleagues build something else. Move distribution settings to the distro, hardware settings to the machine, and package lists to the image.

When a value surprises you, ask BitBake which file set it:

```bash
# In the build directory
bitbake-getvar MACHINE
```

The output lists each assignment with its file and line, then the final value.

## 4.2 `DL_DIR`, `SSTATE_DIR`, and `TMPDIR`

Three variables decide where the large data goes:

| Variable | Default | Content | Share it? |
|---|---|---|---|
| `DL_DIR` | `${TOPDIR}/downloads` | Source archives and Git clones | Yes, between all builds and releases |
| `SSTATE_DIR` | `${TOPDIR}/sstate-cache` | Reusable outputs of tasks | Yes, between builds. See [Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md) |
| `TMPDIR` | `${TOPDIR}/tmp` | Work directories and results | No, one for each build directory |

`TOPDIR` is the build directory. The defaults put both caches inside it, which is the wrong place: each build directory then downloads and compiles everything again. `bitbake-setup` corrects this in the common `site.conf`. For a manual setup, do it yourself:

```bitbake
# conf/site.conf
DL_DIR = "/srv/yocto/downloads"
SSTATE_DIR = "/srv/yocto/sstate"
# Keep the hash equivalence data next to the objects that it describes
BB_HASHSERVE_DB_DIR = "${SSTATE_DIR}"
```

A fourth directory, `PERSISTENT_DIR` (`${TOPDIR}/cache`), holds data that must survive the deletion of `tmp/`, such as the database of the PR service and, by default, the one of the local hash equivalence server. The parse cache is not in it: it is in `tmp/cache/`.

`TMPDIR` must be on a local file system that is case-sensitive. BitBake refuses NFS. Its path must not change either: if you move the build directory, BitBake stops with an error, because the generated files contain absolute paths. Delete `tmp/` and let the shared state restore it.

```mermaid
classDiagram
    direction LR
    class build["build : TOPDIR"] {
        conf/
    }
    class downloads["downloads : DL_DIR"] {
        git2/
        busybox-1.37.0.tar.bz2
    }
    class sstate["sstate-cache : SSTATE_DIR"] {
        objects by unified hash
    }
    class tmp["tmp : TMPDIR"] {
        log/
        stamps/
        pkgdata/
    }
    class work["busybox work : WORKDIR"] {
        T = temp/
        D = image/
        PKGDEST = packages-split/
    }
    class src["sources : UNPACKDIR"] {
        S = busybox-1.37.0/
    }
    class deploy["deploy : DEPLOY_DIR"] {
        images/qemuarm64/
        ipk/
        licenses/
        spdx/
    }
    build --> tmp
    build ..> downloads : often shared
    build ..> sstate : often shared
    tmp --> work
    tmp --> deploy
    work --> src
    downloads ..> src : do_unpack
    work ..> sstate : stores outputs
    work ..> deploy : installs results
```

*Figure D4.1. Directories and the variables that point to them.*

## 4.3 `tmp/work/`: `WORKDIR`, `UNPACKDIR`, `S`, `B`, `D`, `PKGD`, and `temp/`

Each recipe has one work directory for each architecture and version:

```text
tmp/work/<architecture>-<vendor>-<os>/<recipe>/<version>/
```

The first level tells you how widely the result is shared. For `qemuarm64`:

| Directory | Content |
|---|---|
| `x86_64-linux` | Native tools, which run on the build host |
| `cortexa57-oe-linux` | Packages for this CPU tuning, common to all machines that use it |
| `qemuarm64-oe-linux` | Packages for this machine only: kernel, images, and configuration |
| `all-oe-linux` | Packages without binary code |

Inside the work directory:

| Path | Variable | Written by | Content |
|---|---|---|---|
| `sources/` | `UNPACKDIR` | `do_unpack` | Everything that `SRC_URI` lists, local files included |
| `sources/<name>-<version>/` | `S` | `do_unpack`, `do_patch` | The source tree, with patches applied |
| `build/` or same as `S` | `B` | `do_configure`, `do_compile` | Object files. Classes such as `cmake` and `meson` separate it from `S` |
| `image/` | `D` | `do_install` | The files as on the target, before packaging |
| `package/` | `PKGD` | `do_package` | A copy of `D`, where debug information is split |
| `packages-split/` | `PKGDEST` | `do_package` | One tree for each package |
| `recipe-sysroot/` | `RECIPE_SYSROOT` | `do_prepare_recipe_sysroot` | Headers and libraries of the dependencies |
| `recipe-sysroot-native/` | `RECIPE_SYSROOT_NATIVE` | The same task | Tools that run during the build |
| `temp/` | `T` | Every task | Scripts and logs |

To find any of these paths for a recipe, do not guess:

```bash
bitbake-getvar --value -r busybox WORKDIR
bitbake-getvar --value -r busybox S
```

`temp/` is the directory that you open most. For each task, it contains `run.do_<task>`, the exact script that BitBake executed, and `log.do_<task>`, its output. Both are links to the latest run, and the older ones have the process ID as suffix. `log.task_order` lists the tasks in the order of their execution. When a task fails, read its log, then its `run` file: all variables are expanded there.

> **Note:** With `INHERIT += "rm_work"`, only `temp/` survives after a successful build. Exclude the recipe that you debug with `RM_WORK_EXCLUDE += "busybox"`.

A recipe restored from shared state has almost no work directory. If you expected sources and find none, this is the reason. Run `bitbake -c patch busybox` to unpack them, or `devtool modify` to work on them ([Chapter 15](../part-03-recipes-packaging/15-patches-devtool.md)).

> **Legacy LTS (5.0):** `UNPACKDIR` does not exist as a separate directory. Local files are unpacked directly in `WORKDIR`, and Git sources in `${WORKDIR}/git`. [Section 39.4](../part-09-production-maintenance/39-maintenance-migration.md#394-case-study-scarthgap-50-to-wrynose-60) shows how to convert recipes.

## 4.4 `tmp/deploy/`, `tmp/pkgdata/`, `tmp/stamps/`, and `tmp/log/`

**`deploy/`** holds the results for people and for other tools:

| Path | Content |
|---|---|
| `images/<machine>/` | Images, kernel, device trees, bootloader, and manifests |
| `ipk/`, `rpm/`, or `deb/` | Package files, according to `PACKAGE_CLASSES` |
| `licenses/` | License texts and the license manifests of images |
| `spdx/` | SBOM documents |
| `sdk/` | SDK installers |

In `images/`, a file with a date in its name is the real file. The name without the date is a link to the latest one. The `.manifest` file lists the installed packages with their versions, so keep it with each release. The `.testdata.json` file records the variables of the build for `testimage`.

**`pkgdata/`** holds the facts that `do_package` collected: which file is in which package, the sizes, and the runtime dependencies. Query it with `oe-pkgdata-util`:

```bash
oe-pkgdata-util find-path /usr/bin/bzip2      # Package that ships a file
oe-pkgdata-util lookup-recipe busybox-syslog  # Recipe of a package
oe-pkgdata-util list-pkg-files busybox        # Files of a package
```

**`stamps/`** holds empty files that say "this task is done with this hash". BitBake decides what to run by reading them. Next to them, the `.sigdata` files record the inputs of each signature.

**`log/`** holds the logs of BitBake itself. `log/cooker/<machine>/console-latest.log` is the full console output of the last command, including what scrolled away.

**`sysroots-components/`** holds the output of `do_populate_sysroot` for each recipe. The sysroots in the work directories are assembled from it with hard links.

**`buildstats/`** holds the time and the resources used by each task ([Section 38.1](../part-09-production-maintenance/38-performance.md#381-measuring-first-buildstats-and-pybootchartgui)).

![Tree of a build directory with the variable and the content of each folder, colored by what can be deleted](../../illustrations/i4.1-build-tree.svg)

*Figure I4.1. Annotated build tree.*

## 4.5 What is safe to delete, and what each deletion costs

| What you delete | What you lose | Cost of the next build |
|---|---|---|
| `tmp/` | Work directories, stamps, and deployed images | Minutes, if the shared state is complete |
| `tmp/work/<...>/<recipe>/` | The files of one recipe, but not its stamps | Confusing errors: use `bitbake -c clean` instead |
| `bitbake -c clean <recipe>` | Work directory, stamps, and outputs | A restore from shared state |
| `bitbake -c cleansstate <recipe>` | The same, plus its local shared state objects | A real rebuild of the recipe |
| `bitbake -c cleanall <recipe>` | The same, plus its downloads | Download and rebuild. Harmful with a shared `DL_DIR` |
| `sstate-cache/` | All reusable outputs | Hours, except what a mirror supplies |
| `downloads/` | All sources | A complete download. Some old sources may no longer exist upstream |
| `cache/` | PR and hash equivalence databases | Package revisions can go backwards, and equivalences are lost |
| `conf/` | Your configuration | Your own time |

Three practices follow:

- **Do not clean by habit.** BitBake tracks the inputs. If a rebuild does not happen when you expect one, find the missing dependency with [Section 9.7](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md), because `cleansstate` only hides it.
- **When the disk is full, delete `tmp/` first.** It is the largest directory, and the shared state restores its useful part. Then prune the shared state by age.
- **`deploy/` is not an archive.** The next build replaces the links, and a cleanup deletes the images. Copy each release to an artifact server, together with its manifest, SBOM, debug packages, and layer revisions.

BitBake watches the free space through `BB_DISKMON_DIRS`. The `local.conf` template of OE-Core stops new tasks when less than 1 GB is free, and halts the build at 100 MB. The configuration files of `bitbake-setup` do not set the variable: add it to `site.conf`.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Error, TMPDIR has changed location` | The build directory was moved or renamed | Move it back, or delete `tmp/` |
| A setting in `local.conf` has no effect | The distro or the machine assigns it with `=` | `bitbake-getvar`, then use the right file or an override |
| Empty work directory after a successful build | `rm_work`, or the recipe came from shared state | Exclude the recipe, or run the task explicitly |
| Two build directories compile the same things | Caches inside each build directory | Set `DL_DIR` and `SSTATE_DIR` in `site.conf` |
| The build stops with `No new tasks can be executed since the disk space monitor action is "STOPTASKS"!` | Less than 1 GB free | Free space, then start the same command again |

## Summary

- `site.conf` is for the host, `auto.conf` for CI, and `local.conf` for temporary settings. Product settings belong in layers.
- Share `DL_DIR` and `SSTATE_DIR`. Keep `TMPDIR` private and local.
- In a work directory, follow the tasks: `sources`, `build`, `image`, `packages-split`, and always `temp` for the logs.
- `tmp/` is disposable. The caches cost hours, and `deploy/` must be archived elsewhere.

You explore this tree in [Lab 1](../../labs/lab-01-first-build/README.md).

## Review questions

1. A distro sets `PACKAGE_CLASSES = "package_ipk"`. You write `PACKAGE_CLASSES = "package_rpm"` in `local.conf`. Which value wins, and why?
2. `do_install` of a recipe does not install a configuration file. Name the three directories that you inspect, in order.
3. Why does the first level of `tmp/work/` separate `cortexa57-oe-linux` from `qemuarm64-oe-linux`?
4. The disk of a CI runner is full. Rank `tmp/`, `sstate-cache/`, and `downloads/` in the order of deletion, and justify it.
5. A colleague runs `bitbake -c cleanall` on a machine with a shared `DL_DIR`. What can go wrong for the others?
