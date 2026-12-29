# Part II: BitBake internals

From metadata to a graph of tasks, and why a task runs again

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 5 | Metadata language | Lab 2 |
| 6 | Parsing and the datastore | Lab 2 |
| 7 | Execution engine | Lab 3 |
| 8 | Fetchers and source management | |
| 9 | Signatures, shared state, hash equivalence | Lab 4 |

> **Trainer:** Ask each participant for one BitBake problem that cost them a day. Write the list on the board, and return to it at the end of the part.

## Two parsers, five file types

| File | Purpose | Functions and tasks |
|---|---|---|
| `.bb` | One recipe | Yes |
| `.bbappend` | Changes from another layer | Yes |
| `.bbclass` | Shared logic | Yes |
| `.inc` | Shared fragment | Yes |
| `.conf` | Configuration: data only | No |

## Operators act immediately

| Operator | Effect |
|---|---|
| `=` | Set, expand later |
| `:=` | Set, expand now |
| `?=` | Set if there is no value; first wins |
| `??=` | Weak default; last wins |
| `+=` `=+` | Append or prepend, with a space |
| `.=` `=.` | Append or prepend, no space |

`+=` after `??=` loses the weak default.

> **Trainer:** Write FEATURES ??= "wifi" and FEATURES += "bluetooth" on the board, and ask for the value before you show this slide. Most groups give the wrong answer.

## `:append` acts at read time

```bitbake
CFLAGS_DEMO = "-O2"
CFLAGS_DEMO:append = " -g"
CFLAGS_DEMO = "-Os"        # result: -Os -g

A:append:board = " x"      # add x to A, on this board
A:board:append = " x"      # replace A on this board
```

- `:append` needs its own leading space.
- `:remove` runs last. No later assignment cancels it.

## Evaluation order

| When | What happens |
|---|---|
| Parse | `=` `:=` `?=` `+=` `.=` change the normal value |
| Parse | `??=` sets the weak default |
| Parse | `:append` `:prepend` `:remove` are recorded |
| Read, 1 | Select: active override, normal value, or weak default |
| Read, 2 | Apply `:append`, then `:prepend` |
| Read, 3 | Expand references, then apply `:remove` |

Figure D5.1 in the book shows the complete flow.

## Four kinds of functions

| Form | Runs | `d` |
|---|---|---|
| `do_x() {` | In a task, with `/bin/sh` | No |
| `python do_x() {` | In a task | Yes |
| `def f(d):` | Where it is called | Argument |
| `python () {` | At every parse | Yes |

Anonymous Python must be fast: it runs even if nobody builds the recipe.

## `inherit` or `inherit_defer`

```bitbake
PACKAGECONFIG ??= ""
inherit_defer ${@bb.utils.contains('PACKAGECONFIG', \
    'python', 'setuptools3-base', '', d)}
```

- `inherit` decides at this line, before the append files.
- `inherit_defer` decides after them.
- `INHERIT` applies a class to all recipes.
- `require` fails if the file is missing. `include` does not.

## Tasks and events

```bitbake
addtask check_size after do_install before do_package
```

- Without `before`, the task runs only on request.
- `deltask` removes the task and its order. `[noexec]` keeps the order.
- `EXPORT_FUNCTIONS` gives a default that the recipe can replace.
- Always set `[eventmask]` on an event handler.

## Parse order

1. `bblayers.conf`, then each `layer.conf`
2. `bitbake.conf`, which includes:
   - `site.conf`, `auto.conf`, `local.conf`
   - the machine file
   - the distro file
3. `base.bbclass` and the `INHERIT` classes
4. For each recipe: `.bb`, append files, deferred classes, anonymous Python

`local.conf` comes **before** the machine and the distro.

> **Trainer:** This explains why a plain assignment in a distro file wins over local.conf, and why good distro files use weak assignments.

## Datastore: copy-on-write

- Each recipe sees the whole configuration without a copy.
- A read walks up to the parent. The first write copies one variable.
- A variable is a dictionary of flags. The value is one of them.
- Expansion happens at each `getVar()`.
- `setVar()` in Python also drops pending `:append` and `:remove`.

## Datastore: override resolution

{{diagram D6.3}}

> **Trainer:** Walk through OVERRIDES from left to right, and let the group name the current winner at each step. The last match is the result.

## Parse cache

| Change | Effect |
|---|---|
| `DISTRO_FEATURES` in `local.conf` | Parse all recipes |
| `PARALLEL_MAKE` in `local.conf` | Nothing |
| A recipe, include, or class | Parse the recipes that use it |
| A new append file | Parse one recipe |
| `AUTOREV`, `externalsrc` | Parsed at each start |

## Ask BitBake, do not guess

```bash
bitbake-getvar -r busybox SRC_URI
bitbake-getvar -r busybox --value PV
bitbake -e busybox > busybox.env
```

- The history shows each file and line.
- Without `-r`, you see only the base configuration.

## Lab 2. Predict the value

- Read one recipe, one include file, one append file, and `local.conf`.
- Predict 22 variables on paper.
- Check with `verify.sh`, and explain each mistake with `bitbake-getvar`.

**Result:** 23 of 23 predictions are correct.

> **Trainer:** Allow 45 minutes. Let participants work alone for the prediction and in pairs for the explanation. Discuss P04, P13, and P19 with the whole group.

## Processes of a build

- **Client:** command line and user interface
- **Server:** cooker, metadata in memory, `bitbake-cookerdaemon.log`
- **Worker:** starts one process for each task
- **Task:** parses the recipe again, then runs, with `log.do_x` and `run.do_x`

A second worker runs the `fakeroot` tasks under `pseudo`.

## Life of a command

1. The client sends `buildTargets` to the server.
2. The cooker loads the cache and parses what changed.
3. `TaskData` finds a provider for each name, through all dependencies.
4. `RunQueue` builds the task graph and computes the hashes.
5. BitBake checks the stamps and shared state.
6. Workers run the remaining tasks. The client receives the events.

Figure D7.2 in the book shows the messages.

## Which recipe wins?

1. `PREFERRED_VERSION`, in all layers
2. Layer priority
3. `DEFAULT_PREFERENCE`
4. Highest version

Version 1.2 in a layer of priority 10 wins over 2.0 in a layer of priority 5.

`PREFERRED_PROVIDER_virtual/kernel` selects between recipes.

## Dependencies become edges

| Flag | Waits for the task in |
|---|---|
| `after` | The same recipe |
| `[deptask]` | Each recipe in `DEPENDS` |
| `[rdeptask]` | Providers of `RDEPENDS` |
| `[recrdeptask]` | Every recipe reached through tasks |
| `[depends]` | One named recipe |

A failure that disappears on the second attempt means a missing edge.

## Task life cycle

{{diagram D7.3}}

## Parallelism and pressure

```bitbake
BB_NUMBER_THREADS = "16"          # tasks
PARALLEL_MAKE = "-j 16"           # jobs in one task
do_compile[number_threads] = "2"  # one type of task

BB_PRESSURE_MAX_CPU = "15000"     # stall, in µs per second
BB_PRESSURE_MAX_MEMORY = "5000"
```

Memory is the usual limit. Pressure also reacts to the other builds on the host.

> **Trainer:** Show /proc/pressure/memory on the training machine during a build. The numbers in this slide are a start, not a recommendation for all hosts.

## Task environment

- Variables: filtered. Use `BB_ENV_PASSTHROUGH_ADDITIONS` to pass one.
- Tools: native sysroot and `HOSTTOOLS` only
- Network: only for tasks with `[network] = "1"`
- Root: simulated by `pseudo`, in a database for each recipe
- `path mismatch`: a file changed outside `pseudo`

## Reading the graph

```bash
bitbake -g training-image
oe-depends-dot -k bluez5 -w task-depends.dot
bitbake -g -u taskexp_ncurses training-image
```

- `a -> b` means that `a` needs `b`.
- Graph + `buildstats` = critical path
- More cores do not shorten the critical path.

## Lab 3. Explore the task graph

- Predict the edges that each type of dependency creates.
- Create a loop, and read the error message.
- Find the critical path of an image.

**Result:** the task that limits the build time has a name.

> **Trainer:** Allow 60 minutes. Keep the buildstats folder of a build from source, because a build from shared state has a very short critical path.

## `SRC_URI`

```bitbake
SRC_URI = "https://example.com/libfoo-${PV}.tar.gz \
           git://git.example.com/p.git;protocol=https;branch=main;name=p \
           file://0001-fix-cross-build.patch"
SRC_URI[sha256sum] = "..."
SRCREV_p = "..."
```

- The scheme selects the fetcher class.
- Compare a new checksum with the published one before you copy it.

## Fetcher classes

| Class | Schemes | Based on |
|---|---|---|
| `Local` | `file://` | `FetchMethod` |
| `Wget` | `http://`, `https://`, `ftp://` | `FetchMethod` |
| `Git` | `git://` | `FetchMethod` |
| `GitSM` | `gitsm://` | `Git` |
| `Crate` | `crate://` | `Wget` |
| `GoMod` | `gomod://` | `Wget` |

## Fetch order

1. `DL_DIR`, with stamp and checksum
2. `PREMIRRORS`: your mirror
3. The original URL
4. `MIRRORS`: public archives

The checksum of the recipe applies to every source.

## Git sources

- `branch=` is mandatory in 6.0. Otherwise use `nobranch=1`.
- `SRCREV` is a full commit hash.
- `tag=` checks that the tag still points to it.
- `AUTOREV` is for developer builds only.
- `gitsm://` for submodules, `BB_GIT_SHALLOW` for large histories

## Private sources

Metadata says **where**. The host knows **how** to authenticate.

- SSH: key in the agent
- HTTPS: `~/.netrc` or a credential helper
- Never write a secret in `SRC_URI`: it reaches logs, signatures, and the SBOM.
- In CI: a read-only token with a short lifetime

> **Trainer:** Ask what happens to a token that was in a recipe for one day. It is in the Git history, the logs, and the signature files of shared state: revoke it.

## Offline builds

```bitbake
# Fill the mirror
BB_GENERATE_MIRROR_TARBALLS = "1"

# Test the mirror, with an empty DL_DIR
INHERIT += "own-mirrors"
SOURCE_MIRROR_URL = "https://mirror.example.com/yocto-sources"
BB_FETCH_PREMIRRORONLY = "1"
```

`bitbake --runall=fetch training-image` downloads without a build.

## `externalsrc`

- Compiles a folder on your disk, committed or not
- Does not apply the patches of the recipe
- Writes no shared state
- Is **not** reproducible: reject it in CI

Prefer `devtool modify` (Chapter 15).

## Three hashes

| Hash | Computed from |
|---|---|
| Base hash | Code and variables |
| Task hash | Base hash, local files, dependencies |
| Unified hash | Task hash, or an equivalent one from the server |

The unified hash names the stamp and the shared state object.

## Exclude a variable correctly

| Mechanism | Scope |
|---|---|
| `do_x[vardepsexclude]` | One task |
| `VAR[vardepvalue]` | One variable |
| `BB_BASEHASH_IGNORE_VARS` | Whole build |

An exclusion is a promise that the output does not change.

## Setscene tasks

- An object in `SSTATE_DIR` replaces the work of a task.
- `do_populate_sysroot`, `do_package`, and `do_deploy` have objects.
- `do_compile` has none. It is skipped when nobody needs it.
- Paths are replaced by placeholders and corrected on arrival.

## Hash equivalence stops the wave

![Rebuild wave with and without hash equivalence](../illustrations/i9.1-rebuild-wave.svg)

> **Trainer:** Follow one change through both halves of the figure. The key point is that the output of each task is compared, not the input. The dependents are not compiled again, but their packaging tasks can run, because the source package contains the changed file.

## Share the cache

```bitbake
SSTATE_MIRRORS ?= "file://.* https://cache.example.com/sstate/PATH;downloadfilename=PATH"
BB_HASHSERVE_UPSTREAM = "ws://cache.example.com:8686"
```

- Share the objects and the hash server **together**.
- CI writes, developers read.
- `uninative` makes native objects portable between distributions.

## Why did it rebuild?

```bash
bitbake-diffsigs -t training-hello do_compile
bitbake -S printdiff training-image
```

1. Find the first task that ran.
2. Compare its signatures.
3. If a dependency changed, repeat with that task.
4. If nothing changed, look at the mirror and the hash server.

## Lab 4. Find an unexpected rebuild

- A recipe rebuilds on each CI run.
- Find the variable with `bitbake-diffsigs`.
- Keep the information on the target, without the rebuild.
- Watch hash equivalence stop a harmless change.

**Result:** the second run executes no task of the recipe.

## Recap

- Operators act at parse time. `:append` and overrides act at read time.
- `local.conf` comes before the machine and the distro.
- Flags turn `DEPENDS` into edges between tasks.
- Sources are pinned, checked, and mirrored.
- Signatures decide what runs. Outputs decide where a wave stops.

> **Trainer:** Return to the list of problems from the first slide. Ask the group which command they would run first for each of them.
