# BitBake reference card

## Run

| Command | Effect |
|---|---|
| `bitbake <recipe>` | Build (task `do_build`) |
| `bitbake -c <task> <recipe>` | Run one task and what it needs |
| `bitbake <recipe>:do_<task>` | Same, usable for several targets |
| `bitbake mc:<config>:<recipe>` | Build for one multiconfig |
| `bitbake -k <target>` | Continue after an error |
| `bitbake -n <target>` | Dry run |
| `bitbake -p` | Parse only |
| `bitbake -f -c <task> <recipe>` | Force a task; taints its signature |
| `bitbake -C <task> <recipe>` | Invalidate the task, then build |
| `bitbake --runall=fetch <image>` | Run a task for every recipe |
| `bitbake --runonly=<task> <target>` | Run only this task in the graph |
| `bitbake -b <file.bb>` | Run one file, ignore dependencies |
| `bitbake -m` | Stop the server |

## Common tasks

| Task | Use |
|---|---|
| `listtasks` | List the tasks of a recipe |
| `devshell`, `pydevshell` | Shell or Python console in the task environment |
| `menuconfig`, `diffconfig` | Kernel configuration, then a fragment |
| `clean` | Remove work files and stamps |
| `cleansstate` | `clean` + shared state objects |
| `cleanall` | `cleansstate` + downloads |
| `populate_sdk` | SDK for an image |
| `testimage` | Run the runtime tests |

## Main task order

```text
fetch > unpack > patch > prepare_recipe_sysroot
  > configure > compile > install
install > populate_sysroot
install > package > packagedata
  > package_write_{rpm,ipk,deb}
image: rootfs > image > image_complete
```

## Inspect

| Command | Shows |
|---|---|
| `bitbake-getvar -r <recipe> <VAR>` | Value and history of a variable |
| `bitbake-getvar --value -r <recipe> <VAR>` | Value only |
| `bitbake-getvar -r <r> -f <flag> --value <VAR>` | A flag |
| `bitbake -e <recipe>` | Whole environment and history |
| `bitbake -s` | All recipes and versions |
| `bitbake -g <target>` | `task-depends.dot`, `pn-buildlist` |
| `bitbake -g -u taskexp <target>` | Graph browser |

## Rebuilds and signatures

| Command | Effect |
|---|---|
| `bitbake -S none <target>` | Write signatures, run nothing |
| `bitbake -S printdiff <target>` | Compare with the closest known signature |
| `bitbake-diffsigs -t <recipe> do_<task>` | Compare the last two runs |
| `bitbake-dumpsig -t <recipe> do_<task>` | Print the last signature |
| `bitbake --no-setscene <target>` | Ignore shared state |
| `bitbake --setscene-only <target>` | Only restore from shared state |

## Layers and configuration

| Command | Effect |
|---|---|
| `bitbake-layers show-layers` | Active layers and priorities |
| `bitbake-layers add-layer <path>` | Add; `remove-layer` to undo |
| `bitbake-layers create-layer <path>` | New layer from a template |
| `bitbake-layers show-recipes <glob>` | Recipes and their layers |
| `bitbake-layers show-appends` | `.bbappend` files |
| `bitbake-layers show-overlayed` | Shadowed recipes |
| `bitbake-config-build list-fragments` | Configuration fragments |
| `bitbake-config-build enable-fragment <f>` | Enable; `disable-fragment` to undo |
| `bitbake-setup init` | New setup: layers and build directory |
| `bitbake-setup status`, `update` | Compare or sync with the configuration |

## Assignment

Value of `A` after these lines:

| Lines | Value |
|---|---|
| `A = "1"` then `A += "2"` | `"1 2"` |
| `A = "1"` then `A =+ "2"` | `"2 1"` |
| `A = "1"` then `A .= "2"` | `"12"` |
| `A = "1"` then `A =. "2"` | `"21"` |
| `A ?= "1"` then `A ?= "2"` | `"1"` (first wins) |
| `A ??= "1"` then `A ??= "2"` | `"2"` (last wins) |
| `A ??= "1"` then `A += "2"` | `" 2"` (default lost) |
| `B = "1"`, `A := "${B}"`, `B = "2"` | `"1"` (expanded at once) |
| `B = "1"`, `A = "${B}"`, `B = "2"` | `"2"` (expanded on use) |

## Overrides

With `qemuarm64` in `OVERRIDES`:

| Lines | Value |
|---|---|
| `A:append = " 2"` then `A = "1"` | `"1 2"` |
| `A = "1 2 3"` then `A:remove = "2"` | `"1  3"` |
| `A = "1"` then `A:qemuarm64 = "2"` | `"2"` |
| `A = "1"` then `A:append:qemuarm64 = " 2"` | `"1 2"` |
| `A = "1"` then `A:qemuarm64:append = " 2"` | `" 2"` |

`:append`, `:prepend`, and `:remove` apply last, and add no space. `:remove` always wins. The rightmost entry of `OVERRIDES` has the highest priority.

## Syntax

```bitbake
inherit cmake systemd          # class, in a recipe
INHERIT += "buildhistory"      # class, in a .conf file
require foo.inc                # error if missing
include foo.inc                # silent if missing
unset VAR
unset VAR[flag]
export VAR = "x"               # visible in shell tasks

X = "${@bb.utils.contains('DISTRO_FEATURES', \
      'systemd', 'yes', 'no', d)}"

do_install:append() {          # shell
    install -d ${D}${sysconfdir}
}
python do_report() {           # Python
    bb.note(d.getVar("PN"))
}
addtask report after do_install before do_build
deltask report
python __anonymous() {         # end of parsing
    d.setVar("X", "1")
}
```

## Task flags

| Flag | Meaning |
|---|---|
| `[depends]` | `"recipe:do_task"` |
| `[rdepends]` | Same, runtime target |
| `[deptask]` | Task of each `DEPENDS` |
| `[rdeptask]` | Task of each `RDEPENDS` |
| `[recrdeptask]` | Same, recursive |
| `[mcdepends]` | `"mc:from:to:recipe:do_task"` |
| `[dirs]` | Create; last one is the working directory |
| `[cleandirs]` | Empty before the task |
| `[noexec]` | Keep in the graph, do not run |
| `[nostamp]` | Always run |
| `[network]` | `"1"` allows network access |
| `[vardeps]` | Add to the signature |
| `[vardepsexclude]` | Remove from the signature |
| `[file-checksums]` | `"path:True"`, files to track |
| `[prefuncs]`, `[postfuncs]` | Functions around the task |

## Dependencies and providers

| Variable | Meaning |
|---|---|
| `DEPENDS` | Build-time recipes |
| `RDEPENDS:${PN}` | Runtime packages, required |
| `RRECOMMENDS:${PN}` | Runtime packages, optional |
| `PROVIDES`, `RPROVIDES:${PN}` | Extra names |
| `PREFERRED_PROVIDER_virtual/kernel` | Choose the recipe |
| `PREFERRED_VERSION_<recipe>` | Choose a version, `%` is a wildcard |

## Directories

| Variable | Content |
|---|---|
| `WORKDIR` | Work directory of the recipe |
| `UNPACKDIR` | Unpacked sources and local files |
| `S`, `B`, `D` | Source, build, install |
| `T` | Logs and scripts: `log.do_*`, `run.do_*` |
| `DL_DIR`, `SSTATE_DIR` | Downloads, shared state |
| `DEPLOY_DIR_IMAGE` | Images, kernel, bootloader |

## `SRC_URI`

```bitbake
SRC_URI = "git://host/r.git;protocol=https;branch=main \
           https://host/foo-${PV}.tar.gz;name=src \
           file://fix.patch \
           file://doc.patch;apply=no"
SRC_URI[src.sha256sum] = "..."
SRCREV = "<full commit hash>"
```

## Speed and disk

| Variable | Effect |
|---|---|
| `BB_NUMBER_THREADS` | Tasks in parallel |
| `PARALLEL_MAKE` | Jobs in one compile task |
| `BB_PRESSURE_MAX_CPU`, `_IO`, `_MEMORY` | Start no task above this pressure |
| `BB_NO_NETWORK = "1"` | No network at all |
| `BB_DISKMON_DIRS` | Act when the disk is low |
| `INHERIT += "rm_work"` | Delete work files after each recipe |

## Packaging

| Variable | Content |
|---|---|
| `PACKAGES` | Packages, filled from left to right |
| `FILES:${PN}` | Files of a package |
| `CONFFILES:${PN}` | Kept on package upgrade |
| `PACKAGECONFIG` | Enabled options of the recipe |
| `PACKAGECONFIG[x]` | `"on,off,depends,rdepends"` |
| `INSANE_SKIP:${PN}` | QA tests to skip |
| `IMAGE_INSTALL:append = " p"` | Add a package to the image |

`oe-pkgdata-util find-path /usr/bin/x` names the package of a file. `oe-pkgdata-util list-pkg-files <pkg>` lists its files.

## Python helpers

| Call | Returns |
|---|---|
| `d.getVar("X")` | Value, or `None` |
| `d.setVar("X", v)`, `d.appendVar(...)` | Nothing |
| `d.getVarFlag("X", "flag")` | Flag value |
| `d.expand("${PN}")` | Expanded text |
| `bb.utils.contains(var, items, t, f, d)` | `t` if all are present |
| `bb.utils.contains_any(var, items, t, f, d)` | `t` if one is present |
| `bb.utils.filter(var, items, d)` | Items that are present |
| `oe.utils.conditional(var, val, t, f, d)` | `t` if equal |

## Messages

| Shell | Python | Effect |
|---|---|---|
| `bbplain` | `bb.plain()` | Text on the console |
| `bbnote` | `bb.note()` | Log only |
| `bbwarn` | `bb.warn()` | Warning |
| `bberror` | `bb.error()` | Error, the task continues |
| `bbfatal` | `bb.fatal()` | Error, the task stops |

## Find the logs

| Path | Content |
|---|---|
| `${T}/log.do_<task>` | Output of the task |
| `${T}/run.do_<task>` | Script that ran |
| `${T}/log.task_order` | Order of the tasks |
| `tmp/log/cooker/<machine>/` | Console logs |
| `tmp/stamps/` | Stamps and `sigdata` files |
| `tmp/pkgdata/<machine>/` | Package metadata |

## When it fails

| Symptom | Try |
|---|---|
| `Nothing PROVIDES` | Missing layer, wrong name, or skipped recipe |
| `Multiple providers are available` | Set `PREFERRED_PROVIDER_<name>` |
| `basehash value changed` | A value moves between parses, such as `DATETIME` |
| `installed-vs-shipped` | Complete `FILES`, or delete the file |
| Unexpected rebuild | `bitbake-diffsigs -t` on the first task |
| Wrong value | `bitbake-getvar -r`: read the history |
| Change ignored | Check the `.bbappend` with `show-appends` |
| Server does not answer | `bitbake -m`, then delete a stale `bitbake.lock` |
