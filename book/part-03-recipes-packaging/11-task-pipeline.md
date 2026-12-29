# Chapter 11. Task pipeline

A recipe runs a fixed sequence of tasks, and each task has a contract: what it reads, what it writes, and which other recipes it waits for. This chapter follows a source archive through that sequence, then shows how to add a step without damaging the cache.

## Objectives

After this chapter, you can:

- Name the input and output directory of each standard task.
- Say which tasks may use the network, and which ones wait for other recipes.
- Choose the task where a change belongs.
- Add a custom task that is cached, repeatable, and parallel-safe.

## 11.1 `do_fetch`, `do_unpack`, and `do_patch`

| Task | Reads | Writes |
|---|---|---|
| `do_fetch` | `SRC_URI`, `SRCREV`, checksums | `DL_DIR` |
| `do_unpack` | `DL_DIR`, local files | `UNPACKDIR` |
| `do_patch` | Patches in `SRC_URI` | `S` |

`do_fetch` is the only standard build task with network access, granted by `do_fetch[network] = "1"`. For any other task, BitBake cuts the network before it runs the code. A build system that downloads dependencies in `do_compile` therefore fails, usually with a name resolution error. [Chapter 16](16-language-ecosystems.md) shows how each language ecosystem brings its dependencies back into `SRC_URI`.

`do_unpack` empties `UNPACKDIR` first (`[cleandirs]`), so files from a previous version never remain. An entry with `;subdir=name` unpacks to a subdirectory, and `;unpack=0` copies the archive as it is.

`do_patch` applies, in the order of `SRC_URI`, every entry that ends in `.patch` or `.diff`, relative to `S`. Useful parameters:

| Parameter | Effect |
|---|---|
| `;striplevel=0` | Same as `patch -p0`. The default is 1 |
| `;patchdir=src/lib` | Apply in this directory instead of `S` |
| `;apply=no` | Copy the file, but do not apply it |

The tool is Quilt (`PATCHTOOL = "quilt"`). After the task, `S/patches/` holds the series, and `quilt pop` works there. See [Chapter 15](15-patches-devtool.md) for a better workflow.

## 11.2 `do_prepare_recipe_sysroot`, `do_configure`, and `do_compile`

`do_prepare_recipe_sysroot` builds the two directories that make cross-compilation safe. It installs the `do_populate_sysroot` output of every recipe in `DEPENDS`, with hard links where it can:

- `recipe-sysroot/`: headers and libraries for the target
- `recipe-sysroot-native/`: tools that run on the build host

It is the only step where a default build waits for the *output* of other recipes before compiling (`[deptask] = "do_populate_sysroot"`). [Chapter 14](14-sysroots-toolchains.md) describes the content.

`do_configure` and `do_compile` run in `B`. Their default versions in `base.bbclass` do little:

- `do_configure` runs `make clean` if the recipe was configured before with another signature and has a makefile. Set `CLEANBROKEN = "1"` when that target does not work.
- `do_compile` runs `oe_runmake` if it finds a makefile, and does nothing otherwise.

Classes such as `cmake` or `meson` replace both. `oe_runmake` calls `make` with `PARALLEL_MAKE` and `EXTRA_OEMAKE`, and stops the task on error. `EXTRA_OEMAKE` is empty by default, so a makefile that says `CC = gcc` really uses the compiler of the host. The environment has the right `CC`, but an assignment in a makefile wins over the environment. Only the command line of `make` wins over the makefile:

```bitbake
EXTRA_OEMAKE = "'CC=${CC}' 'CFLAGS=${CFLAGS}' 'LDFLAGS=${LDFLAGS}'"
```

If a makefile has a missing dependency, a parallel build fails now and then. `PARALLEL_MAKE = ""` in the recipe confirms the diagnosis. Fix the makefile and send the patch upstream, because the serial build costs time in every build.

To run a build command by hand in the exact environment of the task, use `bitbake -c devshell recipe`.

## 11.3 `do_install` and `do_populate_sysroot`

`do_install` copies files from `B` and `UNPACKDIR` to `D`, which mirrors the root file system of the target. BitBake empties `D` before each run. The task runs under Pseudo, so `chown root:root` works and records the owner without real privileges.

```bitbake
do_install() {
    oe_runmake install DESTDIR=${D} PREFIX=${prefix}

    install -d ${D}${sysconfdir}/acme
    install -m 0644 ${UNPACKDIR}/acme.conf ${D}${sysconfdir}/acme/
}
```

Install nothing outside `D`. A path without `${D}` tries to write to the build host. It fails if you are lucky, because the task has no real root rights.

Two recipes cannot use each other's `D`. What a recipe offers to the others goes through `do_populate_sysroot`, which copies a **subset** of `D`: headers, libraries, and shared data, but not programs or configuration files. `SYSROOT_DIRS` lists the directories. If another recipe needs a file from an unusual place, extend this list instead of reading the work directory of the other recipe:

```bitbake
SYSROOT_DIRS += "${sysconfdir}/acme-schemas"
```

From here, the pipeline splits. `do_populate_sysroot` and `do_package` both follow `do_install`, and they run in parallel. A dependent recipe can start compiling before this one is packaged.

```mermaid
flowchart TD
    subgraph dep["Recipe in DEPENDS"]
        DP["do_populate_sysroot"]
        DD["do_packagedata"]
    end
    subgraph rec["Your recipe"]
        F["do_fetch"] --> U["do_unpack"] --> P["do_patch"]
        F --> PS["do_prepare_recipe_sysroot"]
        P --> C["do_configure"] --> CO["do_compile"] --> I["do_install"]
        PS --> C
        P --> L["do_populate_lic"]
        I --> SY["do_populate_sysroot"]
        I --> PK["do_package"] --> PD["do_packagedata"]
        PD --> Q["do_package_qa"]
        PD --> W["do_package_write_*"]
    end
    DP -->|"[deptask]"| PS
    DD -->|"[deptask]"| PK
```

*Figure D11.1. Default task graph with inter-recipe dependencies.*

The figure leaves out the setscene variants, `do_deploy_source_date_epoch`, and the SPDX tasks. `bitbake -g recipe` writes the complete graph.

## 11.4 `do_package`, `do_packagedata`, `do_package_qa`, and `do_package_write_*`

| Task | Role | Output |
|---|---|---|
| `do_package` | Copies `D` to `package/`, extracts debug symbols, strips, splits the files, computes dependencies | `packages-split/`, one directory per package |
| `do_packagedata` | Publishes the names, versions, and dependencies | `tmp/pkgdata/<machine>/` |
| `do_package_qa` | Checks the packages | Errors and warnings only |
| `do_package_write_rpm`, `_ipk`, `_deb` | Writes the files for each back end in `PACKAGE_CLASSES` | `tmp/deploy/rpm/`, `ipk/`, or `deb/` |

`do_package` waits for the `do_packagedata` of every recipe in `DEPENDS`. It needs to know which package holds `libjson-c.so.5` to write the dependency. The second link to other recipes in the figure is this one.

`do_package_qa` runs the tests listed in `ERROR_QA` and `WARN_QA`. Other tests with the same mechanism run in earlier tasks: license checks in `do_populate_lic`, patch checks in `do_patch`, and configure checks in `do_configure`. [Chapter 29](../part-07-quality-ci/29-build-quality.md) covers the policy.

Each task has its own log. When a package looks wrong, the directories usually tell you more than the log:

```text
tmp/work/<arch>/boardinfo/1.0/
├── sources/            # UNPACKDIR
├── image/              # D, after do_install
├── package/            # copy of D, stripped, with the debug files
├── packages-split/     # one tree per package
├── recipe-sysroot/
├── recipe-sysroot-native/
└── temp/               # log.do_*, run.do_*
```

With `INHERIT += "rm_work"`, BitBake deletes most of this when the recipe is complete. Add the recipe to `RM_WORK_EXCLUDE` while you debug it.

```mermaid
sequenceDiagram
    participant N as Upstream server
    participant DL as DL_DIR
    participant W as Work directory
    participant SR as Other recipes
    participant PD as pkgdata
    participant DE as tmp/deploy
    N->>DL: do_fetch: archive, checksum verified
    DL->>W: do_unpack: UNPACKDIR
    W->>W: do_patch: changes S
    SR->>W: do_prepare_recipe_sysroot: headers, libraries, tools
    W->>W: do_configure, do_compile: S to B
    W->>W: do_install: B to D
    W->>SR: do_populate_sysroot: subset of D
    PD->>W: do_package reads which package owns each library
    W->>W: do_package: D to packages-split
    W->>PD: do_packagedata: names, versions, dependencies
    W->>DE: do_package_write_*: package files
```

*Figure D11.2. Data flow from source to package.*

## 11.5 `do_populate_lic`, `do_deploy`, and SPDX tasks

These tasks produce files for people and tools, not for the root file system.

**`do_populate_lic`** runs after `do_patch`. It verifies `LIC_FILES_CHKSUM` and copies the license texts to `tmp/deploy/licenses/`. It does not depend on `do_compile`, so `bitbake -c populate_lic recipe` checks a license in seconds.

**`do_deploy`** exists only in recipes that inherit `deploy`: kernels, bootloaders, firmware. It copies files to `DEPLOYDIR`, and the shared state code moves them to `DEPLOY_DIR_IMAGE`. The recipe must add the task to the graph:

```bitbake
inherit deploy

do_deploy() {
    install -m 0644 ${B}/firmware.bin ${DEPLOYDIR}/
}
addtask deploy after do_compile before do_build
```

Never write directly to `DEPLOY_DIR_IMAGE`. The file would not be in the shared state object, and it would be missing when the task comes from the cache.

**SPDX tasks.** OE-Core inherits `create-spdx` by default, so every recipe also runs `do_create_recipe_spdx`, `do_create_spdx`, and `do_create_package_spdx`. They describe the recipe, the build, and the packages. The image combines them into one SBOM ([Chapter 33](../part-08-security-compliance/33-sbom.md)).

## 11.6 Adding a custom task without breaking caching: `[cleandirs]`, `[dirs]`, `[vardeps]`, and `[nostamp]`

First decide whether you need a task. If the step belongs to compilation, `do_compile:append()` is simpler. A separate task is justified when it has its own inputs, when it is slow and rarely changes, or when users call it directly.

This task generates a header from variables:

```bitbake
ACME_FEATURES ??= "led buzzer"

python do_generate_config() {
    # The current directory is the last entry of [dirs].
    with open("acme-config.h", "w") as f:
        for name in sorted(d.getVar("ACME_FEATURES").split()):
            f.write("#define HAVE_%s 1\n" % name.upper())
}
do_generate_config[dirs] = "${WORKDIR}/generated"
do_generate_config[cleandirs] = "${WORKDIR}/generated"
addtask generate_config after do_patch before do_compile

CPPFLAGS:append = " -I${WORKDIR}/generated"
```

| Flag | Effect | Typical mistake |
|---|---|---|
| `[dirs]` | Creates the directories, then runs the task in the last one | Relying on the directory of another task |
| `[cleandirs]` | Empties the directories before the task runs | Leaving it out, so old files survive a change |
| `[vardeps]` | Adds variables that BitBake cannot find in the code | Leaving out a name computed at run time |
| `[vardepsexclude]` | Removes a variable from the signature | Hiding a variable that changes the output |
| `[depends]` | Waits for a task of a named recipe, `"zip-native:do_populate_sysroot"` | Using a tool that happens to be in the sysroot |
| `[nostamp]` | Runs the task in every build | Using it to "fix" a missing dependency |
| `[network]` | Gives network access | Downloading files that belong in `SRC_URI` |

Rules that keep the task correct:

1. **Give it a position on both sides.** Without `before`, nothing requires the task, and it never runs in a normal build. Without `after`, it can run before the sources exist.
2. **Write to your own directory.** Two tasks that write to `${B}` are ordered only if one depends on the other.
3. **Read only declared inputs.** The signature follows variables, `SRC_URI` files, and tasks. For another file, use `do_x[file-checksums] += "/path/file:True"`.
4. **Produce the same output for the same input.** Sort lists, and write no date.
5. **Do not use `[nostamp]` in the middle of the graph.** The task gets a new hash in each build, and everything after it runs again.

`[nostamp]` fits tasks at the end of the graph that users call by name, such as `do_devshell` or a flash command.

A custom task has no shared state object by default. That is usually right: when the result of the recipe is in the cache, the task does not run at all. Only a task whose output is used **by other recipes** or as a final product needs one. In that case, prefer `deploy` or `do_populate_sysroot`, which already have the sstate code.

> **Note:** Test a new task twice. Run `bitbake recipe` again and check that nothing runs. Then change one input and check that the task, and only what follows it, runs.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Could not resolve host` in `do_compile` | The build system downloads files | Add them to `SRC_URI`, or disable the download option |
| `Unable to recognise the architecture` in `do_package`, or an `arch` QA error | The makefile used the host compiler | Pass `CC` on the command line with `EXTRA_OEMAKE` |
| The build fails once in ten runs | Missing dependency in the makefile | Confirm with `PARALLEL_MAKE = ""`, then fix the makefile |
| `Permission denied` in `do_install` | The path lacks `${D}` | Pass `DESTDIR`, or patch the install rule |
| A header is missing in another recipe | File outside `SYSROOT_DIRS`, or a missing `DEPENDS` | List `sysroot-destdir/` of the provider |
| A custom task never runs | No `before` in `addtask` | Add it, and check with `bitbake -g` |

## Summary

- Fetch, unpack, and patch prepare `S`. Only `do_fetch` has the network.
- Other recipes are visible through the recipe sysroot, never through their work directories.
- `do_install` fills `D`. Packaging and the sysroot both start from it, in parallel.
- License, deploy, and SPDX tasks run beside the main path.
- A custom task needs a position in the graph, its own directory, and declared inputs.

Practice with [Lab 5](../../labs/lab-05-recipe/README.md).

## Review questions

1. Why does `CC = gcc` in a makefile defeat the environment that BitBake prepares, and which variable solves it?
2. Recipe B needs an XML file that recipe A installs in `/etc/a/`. What must A and B do? What changes if the file is in `/usr/share/a/`?
3. Which tasks of a library must finish before a program that uses it can compile? Is `do_package` one of them?
4. You add `addtask checkstyle after do_patch`. The task never runs during `bitbake recipe`. Why, and is that wrong?
5. A colleague marks a code generation task `[nostamp]` because "it does not notice changes in the schema file". What is the real problem, and the right fix?
