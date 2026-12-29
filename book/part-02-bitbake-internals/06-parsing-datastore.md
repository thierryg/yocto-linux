# Chapter 6. Parsing and the datastore

BitBake reads all metadata into a datastore before it runs a task. This chapter follows that process: the order of the files, the storage of variables, the resolution of overrides, and the cache that makes the next start fast.

## Objectives

After this chapter, you can:

- Say which file wins when several files set the same variable.
- Explain how one recipe gets a private view of the configuration without a full copy.
- Resolve an override by hand and check the result with BitBake.
- Explain why BitBake parses a recipe again, or why it does not.

## 6.1 Parse order: `bblayers.conf`, `layer.conf`, `bitbake.conf`, then recipes and appends

BitBake builds the **base configuration** first:

| Step | Files | Typical content |
|---|---|---|
| 1 | Files given with `-r` | CI settings that others can override |
| 2 | `conf/bblayers.conf` | `BBLAYERS` |
| 3 | `conf/layer.conf` of each layer, in `BBLAYERS` order | `BBPATH`, `BBFILES`, priorities, compatibility |
| 4 | `conf/bitbake.conf`, found through `BBPATH` | Default values, and the includes listed below |
| 5 | Files given with `-R` | CI settings that must win |
| 6 | `base.bbclass`, then the classes in `INHERIT` | Tasks and logic for all recipes |

`bitbake.conf` includes the other configuration files itself. The order in OE-Core 6.0 is:

1. `site.conf`, `auto.conf`, `toolcfg.conf`, and `local.conf`
2. The enabled configuration fragments
3. The machine file, `conf/machine/${MACHINE}.conf`
4. The distro file, `conf/distro/${DISTRO}.conf`, then `defaultsetup.conf`

Notice that `local.conf` comes **before** the machine and the distro. This has practical effects:

- Machine and distro files should use `?=` or `??=` for the values that a user may choose. The value in `local.conf` came first, so it stays.
- A plain `=` in a distro file replaces the value of `local.conf`. To win over it, use an override such as `:forcevariable`, or change the distro.
- `local.conf` cannot see a value set by the machine. `:=` there expands too early.

> **Legacy LTS (5.0):** Release 5.0 has no configuration fragments and no `toolcfg.conf`.

BitBake then parses each recipe that `BBFILES` finds, and that `BBMASK` does not hide. Each recipe starts from the base configuration. The steps are always the same:

```mermaid
sequenceDiagram
    participant C as Parser process
    participant D as Datastore copy
    participant A as Statement list
    C->>D: createCopy() of the configuration
    C->>A: Parse the .bb file and its includes
    A->>D: eval(): assignments, inherit, addtask
    loop Each append file, by layer priority
        C->>A: Parse the .bbappend file
        A->>D: eval()
    end
    C->>D: Read the deferred classes
    C->>D: Expand variable names, such as RDEPENDS:${PN}
    C->>D: Run the anonymous Python functions
    C->>D: Add the tasks, compute the base hashes
    D-->>C: Data for the cache
    Note over C,D: Same final steps for each BBCLASSEXTEND variant
```

*Figure D6.2. Parsing one recipe.*

Three consequences explain many surprises:

- Append files are part of the recipe before any anonymous function runs. An append file can therefore change what such a function sees.
- A class read with `inherit_defer` comes after the append files.
- Variable **names** are expanded once, at the end. Until then, `RDEPENDS:${PN}` and `RDEPENDS:hello` are two different variables. Use the same spelling as the recipe in an append file.

## 6.2 `DataSmart`: copy-on-write storage, lazy expansion, and flags

The datastore, the `d` of all Python code, is an object of the class `DataSmart` in `bitbake/lib/bb/data_smart.py`. It stores every variable as a dictionary of flags. The value itself is the flag `_content`.

```mermaid
classDiagram
    class DataSmart {
        +dict
        +overridedata
        +overrides
        +expand_cache
        +getVar(var, expand)
        +setVar(var, value)
        +getVarFlag(var, flag, expand)
        +expand(text)
        +createCopy()
    }
    class VariableParse {
        +references
        +execs
        +contains
    }
    class DataContext {
        +metadata
    }
    class VariableHistory {
        +variables
        +record(...)
        +emit(...)
    }
    class IncludeHistory {
        +filename
        +include(filename)
    }
    class ExpansionError {
        +variable
        +expression
    }
    DataSmart ..> VariableParse : creates on expansion
    DataSmart *-- VariableHistory : varhistory
    DataSmart *-- IncludeHistory : inchistory
    DataSmart ..> ExpansionError : raises
    VariableParse ..> DataContext : evaluates Python with
    DataSmart o-- DataSmart : _data, the parent store
```

*Figure D6.1. Datastore classes in BitBake.*

**Copy-on-write.** A build has thousands of recipes, and the configuration has thousands of variables. BitBake does not copy them for each recipe. `createCopy()` returns a store that is almost empty and has a link, `_data`, to its parent. A read walks up the links until it finds the variable. The first write copies this one variable into the new store, with all its flags. The parent never changes, so recipes cannot disturb each other.

**Lazy expansion.** `getVar("A")` expands `${...}` at the time of the call. The stored text keeps its references. `getVar("A", False)` returns the text without expansion, which is useful in classes that move values around. The store keeps expanded values in `expand_cache`, and clears the entries when a variable changes.

**References.** During an expansion, a `VariableParse` object records each variable and function that the text uses. The signature code (Section 9.1) reads this record. A variable read through a computed name is not in it.

The following code runs in any Python task, or in `bitbake -c pydevshell <recipe>`:

```python
d.getVar("S")                       # expanded value, or None
d.getVar("S", False)                # stored text, such as ${UNPACKDIR}/${BP}
d.getVarFlag("do_compile", "dirs")  # one flag
d.expand("${D}${bindir}")           # expand any text

local = d.createCopy()              # private copy: changes do not leak
local.setVar("PV", "9.9")
local.getVar("BP")                  # uses the new PV
```

> **Note:** `setVar()` in Python is stronger than `=` in a file. It also removes the pending `:append`, `:prepend`, and `:remove` operations of the variable, and its active override values.

## 6.3 `OVERRIDES` resolution, step by step

`OVERRIDES` is a list separated by colons. The entry on the right has the highest priority. OE-Core builds the list from general to specific:

| Part of `OVERRIDES` | Example for `qemuarm64` |
|---|---|
| Operating system and architecture | `linux:aarch64` |
| Recipe and layer | `pn-zlib:layer-core` |
| `MACHINEOVERRIDES` | `qemuall:aarch64:qemuarm64` |
| `DISTROOVERRIDES` | The distro name |
| `CLASSOVERRIDE` | `class-target`, `class-native`, `class-nativesdk` |
| Toolchain and C library | `toolchain-gcc`, `libc-glibc` |
| Always last | `forcevariable` |

Consider this configuration:

```bitbake
CONSOLE = "ttyS0"
CONSOLE:aarch64 = "ttyAMA0"
CONSOLE:qemuarm64 = "ttyAMA1"
CONSOLE:append:qemuarm64 = " debug"
```

When a task calls `d.getVar("CONSOLE")`, BitBake does the following:

1. It takes the list of all the override forms of `CONSOLE` that the parser recorded in `overridedata`.
2. It walks through `OVERRIDES` from left to right and keeps the last form whose name matches. `aarch64` matches first, then `qemuarm64` replaces it. The value is `ttyAMA1`.
3. If nothing matches, it takes the normal value, or else the weak default.
4. It applies the `:append` and `:prepend` operations whose own condition is active. The value is now `ttyAMA1 debug`.
5. It expands the references.
6. It applies the active `:remove` operations.

The next figure shows the memory for this example.

```mermaid
classDiagram
    direction TB
    class before["dict, after the parse"] {
        CONSOLE[_content] = ttyS0
        CONSOLE[:append] = debug, if qemuarm64
        CONSOLE:aarch64[_content] = ttyAMA0
        CONSOLE:qemuarm64[_content] = ttyAMA1
    }
    class od["overridedata : dict"] {
        CONSOLE = aarch64, qemuarm64
    }
    class ov["OVERRIDES : list"] {
        1 = aarch64
        2 = qemuarm64
        3 = forcevariable
    }
    class after["getVar(CONSOLE) : str"] {
        selected = ttyAMA1
        after append = ttyAMA1 debug
    }
    before --> od : indexed by
    od --> after : candidates
    ov --> after : priority
```

*Figure D6.3. Datastore state before and after override resolution.*

The dictionary does not change during the read: only the returned value depends on `OVERRIDES`. If Python code changes `OVERRIDES` on a copy of the datastore, the same variable immediately gives another value. Multilib and the packaging code use this method.

Two conditions can be combined, as in `CONSOLE:qemuarm64:mydistro`. Both names must be in `OVERRIDES`.

`OVERRIDES` can itself depend on variables that have overrides. BitBake computes it again until the result is stable, and stops with an error after five attempts.

> **Note:** In release 6.0, `forcevariable` is stronger than the `libc-*` overrides. This was not the case in older releases, including 5.0.

## 6.4 Parse cache, and what invalidates it

Parsing all layers takes tens of seconds or more, on all CPU cores (`BB_NUMBER_PARSE_THREADS`). BitBake saves the facts that it needs to plan a build, such as `PROVIDES`, `DEPENDS`, the task list, and the base hashes, in `tmp/cache/`. It does not save the datastore. The worker parses the recipe again before it runs a task.

The cache works at two levels.

**The whole cache** belongs to one configuration. The file name `bb_cache.dat.<hash>` contains a hash of the base configuration. A change in `local.conf` gives another hash, and BitBake parses everything. The next line shows the result:

```text
Parsing recipes: 100% |#######################################| Time: 0:00:41
```

`BB_HASHCONFIG_IGNORE_VARS` lists the variables that do not count, such as `BB_NUMBER_THREADS`, `PARALLEL_MAKE`, and the proxy settings.

**One recipe** becomes invalid in the cache when:

- The recipe file, or a file it includes or inherits, has another modification time, size, or inode.
- A file that the parser looked for, and did not find, now exists. A new class in a layer with a higher priority is one example.
- The list of its append files changed.
- A local file in `SRC_URI` appeared or disappeared.

Some recipes are never in the cache: those with `SRCREV = "${AUTOREV}"`, and those that set `BB_DONT_CACHE`, as `externalsrc` does. Each start of BitBake parses them again. If the "Parsing recipes" step always shows a few recipes, look for these two.

BitBake runs as a server that stays in memory between commands. It watches the configuration files and parses again when they change. A file read by custom Python code is not on the watch list. Declare it, or the change has no effect:

```bitbake
python () {
    path = d.getVar("BOARD_TABLE")
    bb.parse.mark_dependency(d, path)
    with open(path) as f:
        d.setVar("BOARD_COUNT", str(len(f.readlines())))
}
```

## 6.5 `BBCLASSEXTEND` and recipe variants

One recipe file can produce several recipes. `BBCLASSEXTEND` lists the extra variants:

```bitbake
# In the zlib recipe of OE-Core
BBCLASSEXTEND = "native nativesdk"
```

BitBake parses the file once and applies the append files. It then makes one copy of the datastore for each variant and completes each copy separately (Figure D6.2). The copy-on-write storage makes these copies cheap. The result is three recipes with their own tasks:

| Variant | `PN` | `CLASSOVERRIDE` | Runs on |
|---|---|---|---|
| Base | `zlib` | `class-target` | The target |
| `native` | `zlib-native` | `class-native` | The build host |
| `nativesdk` | `nativesdk-zlib` | `class-nativesdk` | The SDK host |

BitBake names a variant by a prefix on the file name: `virtual:native:/path/zlib_1.3.2.bb`. You see this form in error messages and logs.

Use the class overrides to change one variant:

```bitbake
EXTRA_OECONF:append:class-native = " --disable-gui"
DEPENDS:append:class-target = " systemd"
```

`pn-` overrides use the final recipe name, so `pn-zlib` does not match `zlib-native`. A recipe that exists only as a native tool should `inherit native` and use the file name `name-native_1.0.bb`.

`MULTILIB_VARIANTS` and the `multilib` class use the same mechanism to build 32-bit libraries for a 64-bit target. `bitbake-layers show-recipes -i native` lists recipes that inherit a class.

## 6.6 Inspection with `bitbake-getvar` and `bitbake -e`

Never guess a value: ask BitBake.

```bash
# Value and history in the base configuration
bitbake-getvar DISTRO_FEATURES

# In one recipe: this is a different datastore
bitbake-getvar -r busybox SRC_URI

# The value only, for scripts
bitbake-getvar -r busybox --value PV

# The stored text, or one flag
bitbake-getvar -r busybox --value -u S
bitbake-getvar -r busybox --value -f dirs do_compile

# The complete datastore of a recipe, functions included
bitbake -e busybox > busybox.env
```

The history shows each operation with its file and line. For the example in Section 6.3, it looks like this:

```text
#
# $CONSOLE [4 operations]
#   set /build/conf/local.conf:40
#     "ttyS0"
#   override[aarch64]:set /build/conf/local.conf:41
#     "ttyAMA0"
#   override[qemuarm64]:set /build/conf/local.conf:42
#     "ttyAMA1"
#   :append[qemuarm64] /build/conf/local.conf:43
#     " debug"
# pre-expansion value:
#   "ttyAMA1 debug"
CONSOLE="ttyAMA1 debug"
```

The operations are in the order of the files. The last `set` wins, unless an `override[...]` line is active. `set?` marks a `?=`, and a `:append` line applies at the end, wherever it is in the list. If the line that you expect is missing, BitBake did not read your file, or your override has another name.

> **Warning:** Always use `-r` for a variable that a recipe can change. Without it, `bitbake-getvar` shows only the base configuration, and `PN`-specific settings have no effect there.

In a class or recipe under development, `bb.warn("S is %s" % d.getVar("S"))` in an anonymous function prints the value at parse time. Remove it before you commit.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| A value in `local.conf` has no effect | The distro or machine uses `=` later | Check the history with `bitbake-getvar`, then use an override |
| An append file has no effect | The version in its name does not match, or the layer is not in `BBLAYERS` | `bitbake-layers show-appends` |
| `RDEPENDS:hello` in an append file loses the recipe's value | The recipe uses `RDEPENDS:${PN}` | Use the same name in both files |
| `variable A references itself!` | `A = "${A} x"` | Use `A:append`, `A +=`, or `A := "${A} x"` |
| Every command parses some recipes again | `AUTOREV` or `externalsrc` | Fix the revision, or remove the external source |
| A new value in a data file is ignored | Custom Python code reads a file without declaring it | `bb.parse.mark_dependency()` |

## Summary

- BitBake reads the layers, then `bitbake.conf`, which includes `local.conf` before the machine and the distro.
- Each recipe gets a copy-on-write view of the configuration. Append files, deferred classes, and anonymous Python follow in this order.
- A variable is a dictionary of flags. Selection, append, expansion, and removal happen at read time.
- The rightmost matching name in `OVERRIDES` wins.
- The parse cache depends on the configuration hash and on every file that the parser read or looked for.

Practice with [Lab 2](../../labs/lab-02-predict-value/README.md).

## Review questions

1. `local.conf` sets `A = "1"`, and the distro file sets `A = "2"`. Which value wins, and why? What changes if the distro uses `?=`?
2. What does BitBake copy when a recipe changes one variable of the base configuration?
3. `OVERRIDES` contains `qemuall:aarch64:qemuarm64`, in this order. What is `A` if `A:aarch64`, `A:qemuall`, and the plain `A` are set?
4. You change `PARALLEL_MAKE` in `local.conf`. Does BitBake parse all recipes again? And if you change `DISTRO_FEATURES`?
5. Why does `EXTRA_OECONF:pn-zlib` in `local.conf` not affect `zlib-native`?
