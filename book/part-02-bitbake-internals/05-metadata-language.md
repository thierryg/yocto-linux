# Chapter 5. Metadata language

BitBake metadata looks like shell, but it follows other rules. This chapter gives the exact meaning of each operator and statement, and shows when BitBake evaluates it.

## Objectives

After this chapter, you can:

- Say which statements each file type accepts.
- Predict the final value of a variable that several operators change.
- Choose between `:append` and `+=`, and between `inherit` and `inherit_defer`.
- Write shell tasks, Python tasks, anonymous Python functions, and event handlers.

## 5.1 File types: `.bb`, `.bbappend`, `.bbclass`, `.conf`, and `.inc`

BitBake has two parsers. The configuration parser reads `.conf` files and accepts only assignments and a few directives. The recipe parser reads the other types and adds functions, tasks, and classes.

| File | Purpose | Found through | Accepts functions and tasks |
|---|---|---|---|
| `name_version.bb` | One recipe | `BBFILES` | Yes |
| `name_version.bbappend` | Changes to a recipe of another layer | `BBFILES`, matched by file name | Yes |
| `name.bbclass` | Shared logic | `BBPATH`, in a `classes*` folder | Yes |
| `name.inc` | Shared fragment of recipes or configuration | `include` or `require` | Yes |
| `name.conf` | Layer, machine, distro, or build configuration | `BBPATH`, in `conf/` | No |

A function or an `inherit` line in a `.conf` file stops the parser with `ParseError ... unparsed line`. Use the `INHERIT` variable there (Section 5.6).

The file name of a recipe sets `PN` and `PV`: `libfoo_1.4.bb` gives `PN = "libfoo"` and `PV = "1.4"`. The underscore is the separator, so a recipe name cannot contain one.

An append file applies to the recipe with the same base name. A `%` matches the rest of the name: `libfoo_1.%.bbappend` applies to version 1.4 and to version 1.5. When several append files match, BitBake reads them in order of layer priority, lowest first. The layer with the highest priority therefore has the last word.

Class files can live in three folders. The folder limits where the class can be used:

| Folder | Used by |
|---|---|
| `classes-recipe/` | `inherit` in a recipe or in a class |
| `classes-global/` | The `INHERIT` variable |
| `classes/` | Both |

## 5.2 Assignment operators: `=`, `:=`, `?=`, `??=`, `+=`, `=+`, `.=`, and `=.`

BitBake runs the statements of a file from top to bottom. Each operator below acts at that moment on the value that the variable holds **so far**.

| Operator | Effect | Notes |
|---|---|---|
| `A = "x"` | Set | References stay unexpanded until the variable is read |
| `A := "x"` | Set, with immediate expansion | Uses the values known at this line |
| `A ?= "x"` | Set if `A` has no value yet | The first `?=` wins |
| `A ??= "x"` | Set a weak default | Used only if nothing else sets `A`; the last `??=` wins |
| `A += "x"` | Append with a space | Acts immediately |
| `A =+ "x"` | Prepend with a space | Acts immediately |
| `A .= "x"` | Append without a space | Acts immediately |
| `A =. "x"` | Prepend without a space | Acts immediately |

Most surprises come from three rules:

```bitbake
# 1. "=" is lazy, ":=" is not.
LEVEL = "1"
LAZY = "v${LEVEL}"
FIXED := "v${LEVEL}"
LEVEL = "2"
# LAZY is "v2", FIXED is "v1"

# 2. "+=" ignores a weak default and hides it.
FEATURES ??= "wifi"
FEATURES += "bluetooth"
# FEATURES is " bluetooth": wifi is lost

# 3. "?=" depends on the order of the files.
SERIAL ?= "ttyS0"
SERIAL ?= "ttyAMA0"
# SERIAL is "ttyS0"
```

The second rule has a simple cause. BitBake stores a weak default in a separate slot of the variable. The operators that act immediately look only at the normal value, find nothing, and create one. To extend a variable that may hold only a weak default, use `:append` (Section 5.3).

Use `:=` for a value that depends on the position in the files. The usual case is the folder of an append file:

```bitbake
# In an append file: THISDIR changes from file to file, so expand it now.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
```

Quote values with double or single quotes, and put a space on each side of the operator: BitBake warns if one is missing. `unset A` removes a variable, and `export A` puts it in the environment of tasks.

## 5.3 Override syntax: `:append`, `:prepend`, `:remove`, and conditional overrides

`:append`, `:prepend`, and `:remove` do not change the value when they are parsed. BitBake records them next to the variable and applies them each time the variable is **read**, whatever the order of the files:

```bitbake
CFLAGS_DEMO = "-O2"
CFLAGS_DEMO:append = " -g"
CFLAGS_DEMO = "-Os"
# The value is "-Os -g": the later "=" does not cancel ":append"
```

| | `+=` | `:append` |
|---|---|---|
| Applied | At this line of the parse | When the variable is read |
| A later `=` | Cancels it | Does not cancel it |
| Keeps a `??=` default | No | Yes |
| Adds a space | Yes | No: write it in the value |
| Fits | The file that owns the variable | An append file, `local.conf`, or a distro |

`:remove` deletes whole words. It splits the value at white space and compares complete words, so `:remove = "usb"` leaves `usb-host` alone. It runs last, after all appends, and also filters the value of a conditional override. No later assignment can bring the word back. Only Python code that calls `d.setVar()` can, because that call drops the recorded operations. Avoid `:remove` in a layer that other teams use.

A **conditional override** selects a value when its name is in the `OVERRIDES` list, which holds the machine, the distro, the architecture, and more (Section 6.3):

```bitbake
CONSOLE = "ttyS0"
CONSOLE:qemuarm64 = "ttyAMA0"

# Add only for one machine
EXTRA_OECONF:append:qemuarm64 = " --enable-virt"
```

The position of the override changes the meaning:

| Statement | Meaning |
|---|---|
| `A:append:qemuarm64 = " x"` | Append `x` to `A`, but only for `qemuarm64` |
| `A:qemuarm64:append = " x"` | Append `x` to the value `A:qemuarm64`, which then replaces `A` |

The second form is a frequent bug. If `A:qemuarm64` was never set, the result is ` x` alone, and the value of `A` is lost.

An override name uses lowercase letters, digits, and hyphens. BitBake does not treat an uppercase suffix as an override.

The next diagram puts the operators in the order in which they act.

```mermaid
flowchart TD
    subgraph P["Parse time: file by file, line by line"]
        A["=  :=  ?=<br/>+=  =+  .=  =."] --> N["Normal value"]
        B["??="] --> W["Weak default"]
        C[":append  :prepend  :remove"] --> L["Recorded operations"]
    end
    subgraph R["Read time: each getVar()"]
        S{{"Active override,<br/>such as A:qemuarm64?"}}
        S -->|Yes| V1["Take the override value"]
        S -->|No| V2["Take the normal value,<br/>or else the weak default"]
        V1 --> X["Apply :append,<br/>then :prepend"]
        V2 --> X
        X --> E["Expand ${VAR} and ${@...}"]
        E --> M["Apply :remove"]
    end
    N --> S
    W --> S
    L --> S
```

*Figure D5.1. Operator evaluation order.*

> **Warning:** Do not combine the two families, as in `A:append += "x"`. BitBake accepts the line with the warning "is not a recommended operator combination". The underscore syntax of old releases, such as `A_append`, is a fatal error.

## 5.4 Variable flags and inline Python `${@...}`

A **flag** is a named attribute of a variable or of a task. You set it with square brackets, and the operators of Section 5.2 work on it:

```bitbake
do_compile[network] = "1"
do_deploy[cleandirs] = "${DEPLOYDIR}"
SRC_URI[sha256sum] = "5f2c..."
```

BitBake gives a meaning to some flags of tasks:

| Flag | Effect |
|---|---|
| `[dirs]` | Folders created before the task runs; the last one is the working folder |
| `[cleandirs]` | Folders emptied before the task runs |
| `[depends]`, `[deptask]`, `[rdeptask]`, `[recrdeptask]` | Dependencies between tasks (Section 7.3) |
| `[noexec]` | The task does nothing, but keeps its place in the graph |
| `[nostamp]` | The task runs in every build |
| `[network]` | The task can use the network (Section 7.5) |
| `[lockfiles]` | Locks held while the task runs |
| `[prefuncs]`, `[postfuncs]` | Functions called before and after the task body |
| `[vardeps]`, `[vardepsexclude]`, `[vardepvalue]` | Changes to the signature (Section 9.2) |

Flags do not support `:append` or conditional overrides. Change them conditionally with inline Python.

`${@...}` holds a Python **expression**. BitBake evaluates it each time it expands the variable, and replaces it with the result converted to a string. The datastore is available as `d`, and so are the modules `bb`, `oe`, and `os`:

```bitbake
# Add an option only when the feature is enabled
EXTRA_OEMAKE += "${@bb.utils.contains('DISTRO_FEATURES', 'systemd', 'SYSTEMD=1', '', d)}"

# Major and minor version, for a download path
SHRT_VER = "${@'.'.join(d.getVar('PV').split('.')[0:2])}"
```

Keep these expressions short and free of side effects: BitBake can evaluate them many times. Prefer `bb.utils.contains()` and `bb.utils.filter()` for tests on lists. BitBake knows these functions and puts only the tested word in the signature, so another change to `DISTRO_FEATURES` does not cause a rebuild.

A reference to a variable that does not exist is not an error. BitBake leaves the text `${NAME}` as it is. In a shell function, the shell then reads it as a shell variable.

## 5.5 Shell functions, Python functions, and anonymous Python

```bitbake
# 1. Shell function: runs with /bin/sh. Do not use Bash syntax.
do_install() {
    install -d ${D}${bindir}
    install -m 0755 ${B}/hello ${D}${bindir}/
}

# 2. BitBake Python function: a task, or a function called by one.
python do_report() {
    bb.note("Version %s for %s" % (d.getVar("PV"), d.getVar("MACHINE")))
}
addtask report

# 3. Python function: for use in ${@...} and in other Python code.
def short_version(d):
    return ".".join(d.getVar("PV").split(".")[:2])

# 4. Anonymous Python function: runs at the end of the parse.
python () {
    if d.getVar("TARGET_ARCH") == "riscv64":
        raise bb.parse.SkipRecipe("not ported to RISC-V")
}
```

| Type | Runs | Has `d` | Can be extended with `:append` |
|---|---|---|---|
| Shell function | In a task | No: BitBake expands `${VAR}` in the text first | Yes |
| `python name()` | In a task | Yes | Yes |
| `def name(d)` | Where it is called | Only as an argument | No |
| `python ()` | At each parse of the recipe | Yes | No, but you can write several |

Four details matter in practice:

- BitBake writes each function to a script, `${T}/run.do_<task>.<pid>`, with all variables expanded. Read this file to see what really ran.
- A shell function starts with error checking on: a command that fails stops the task. A failure on the left side of a pipe is not detected.
- The body of `:append` for a shell function needs its own complete lines. `do_install:append() { ... }` adds text at the end of the body.
- Anonymous functions run after the append files, on the final values, in the order in which BitBake read them. `d.setVar()` there drops the recorded `:append`, `:prepend`, and `:remove` operations of the variable. Use `d.appendVar()` to add text.

> **Warning:** An anonymous function runs for every parse of the recipe, even if the recipe is never built. Never start a slow command or access the network there.

## 5.6 `inherit`, `inherit_defer`, `INHERIT`, `include`, `require`, and `include_all`

| Statement | Reads | If the file is missing | Evaluated |
|---|---|---|---|
| `inherit name` | A class | Error | At this line |
| `inherit_defer name` | A class | Error | After the recipe and its append files |
| `INHERIT += "name"` | A class, for all recipes | Error | After all configuration files |
| `include file` | One file | Ignored | At this line |
| `require file` | One file | Error | At this line |
| `include_all file` | The file from **each** layer that has it | Ignored | At this line |

`include` and `require` look first in the folder of the current file, then in `BBPATH`, and stop at the first match. `include_all` reads the same relative path in all the folders of `BBPATH`. OE-Core uses it to collect the maintainers files of all layers:

```bitbake
include_all conf/distro/include/maintainers.inc
```

`inherit` expands its argument when the parser reaches the line. An append file comes later, so it cannot change the choice. `inherit_defer` waits until the append files are read, which makes conditional classes work as expected:

```bitbake
PACKAGECONFIG ??= ""

# A layer can add "python" to PACKAGECONFIG in an append file,
# and the class is then inherited.
inherit_defer ${@bb.utils.contains('PACKAGECONFIG', 'python', 'setuptools3-base', '', d)}
```

The price is that a deferred class is read last. Its plain `=` assignments replace those of the recipe. Classes meant for `inherit_defer` should set defaults with `?=` or `??=`.

A class is read once, even if several files inherit it. BitBake defers the classes listed in `BB_DEFER_BBCLASSES` in all cases. OE-Core lists `native`, `nativesdk`, `cross`, and `crosssdk`, which must see the complete recipe.

> **Legacy LTS (5.0):** Release 5.0 has `inherit_defer`, but not `include_all`, `addfragments`, or `BB_DEFER_BBCLASSES`.

## 5.7 `addtask`, `deltask`, `EXPORT_FUNCTIONS`, and event handlers

A function becomes a task with `addtask`. The keywords `after` and `before` give its place in the recipe. BitBake adds the `do_` prefix if you omit it.

```bitbake
python do_check_size() {
    path = d.expand("${D}${bindir}/hello")
    limit = int(d.getVar("HELLO_MAX_SIZE"))
    if os.path.getsize(path) > limit:
        bb.fatal("%s is larger than %d bytes" % (path, limit))
}
HELLO_MAX_SIZE ?= "65536"
addtask check_size after do_install before do_package
```

Without `before`, nothing depends on the task, and it runs only on request: `bitbake -c check_size hello`. This is the first thing to check when a new task "does not run".

`deltask do_name` removes a task and its links. The tasks before and after it are then no longer ordered through it. To keep the order, set `do_name[noexec] = "1"` instead.

`EXPORT_FUNCTIONS` lets a class offer a default that a recipe can replace and still call. The class names its function `<class>_<function>`. Use an underscore, not a hyphen, in the name of such a class: BitBake rejects an exported shell function whose name has a hyphen.

```bitbake
# acme_tool.bbclass
acme_tool_do_configure() {
    ./configure --prefix=${prefix}
}
EXPORT_FUNCTIONS do_configure
```

```bitbake
# The recipe
inherit acme_tool

do_configure() {
    sed -i 's/-O3/-O2/' ${S}/configure
    acme_tool_do_configure
}
```

An **event handler** is a Python function that BitBake calls when something happens in the build. Register it with `addhandler`, usually in a class listed in `INHERIT`, and always select the events with the `[eventmask]` flag:

```bitbake
# build-notify.bbclass
python notify_handler() {
    if isinstance(e, bb.event.BuildCompleted):
        bb.note("Build finished, %d failure(s)" % e.getFailures())
    elif isinstance(e, bb.build.TaskFailed):
        bb.warn("Failed: %s %s" % (e.pn, e.task))
}
addhandler notify_handler
notify_handler[eventmask] = "bb.event.BuildCompleted bb.build.TaskFailed"
```

The event is available as `e`, and the datastore as `d`. A handler without a mask receives every event of the build and slows it down.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| A feature disappears after `+=` in `local.conf` | The variable had only a weak default | Use `:append` with a leading space |
| Two words are glued together | `:append` without a leading space | Add the space in the value |
| The base value is lost for one machine | `A:machine:append` instead of `A:append:machine` | Swap the two parts |
| `ParseError ... unparsed line` in a `.conf` file | A function or `inherit` in a configuration file | Move the code to a class, and use `INHERIT` |
| A class choice in an append file has no effect | The recipe uses `inherit` with a condition | Use `inherit_defer` in the recipe |
| A new task never runs | `addtask` without `before` | Add `before do_build` or another task |

## Summary

- `.conf` files hold data only. Functions, tasks, and `inherit` need the recipe parser.
- `=`, `?=`, `+=`, and similar operators act while the file is parsed. `??=`, `:append`, `:prepend`, `:remove`, and overrides act when the variable is read.
- `:append` survives a later `=`, and `:remove` runs last.
- Anonymous Python runs at the end of every parse. Tasks run only when the build needs them.
- `inherit_defer` lets append files influence which class is inherited.

Practice with [Lab 2](../../labs/lab-02-predict-value/README.md).

## Review questions

1. `IMAGE_FSTYPES ??= "ext4"` is in a machine file, and `local.conf` holds `IMAGE_FSTYPES += "wic"`. What is the value, and how do you get both types?
2. What is the difference between `A:append:board = " x"` and `A:board:append = " x"`?
3. A distro sets `PACKAGECONFIG:remove:pn-curl = "ldap"`. How can a product layer enable `ldap` again?
4. Why must `FILESEXTRAPATHS:prepend` use `:=` with `THISDIR`?
5. When does an anonymous Python function run, and which values does it see?
6. You add a task with `addtask sign after do_compile`, and it does not run. Why?
