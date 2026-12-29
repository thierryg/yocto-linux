# Chapter 7. Execution engine

After the parse, BitBake chooses the recipes, builds a graph of tasks, and runs it on all cores. This chapter explains each step, and how to read the graph when the build does something unexpected.

## Objectives

After this chapter, you can:

- Name the processes of a build and find their logs.
- Explain why BitBake chose one recipe and not another.
- Select the right type of dependency for a task.
- Tune the parallelism of a build host.
- Find the path that limits the build time.

## 7.1 Client, server, cooker, and worker processes

| Process | Role | Trace |
|---|---|---|
| Client | Parses the command line and runs the user interface, `knotty` by default | `tmp/log/cooker/<machine>/` |
| Server | Holds the metadata in memory and runs the **cooker** | `bitbake-cookerdaemon.log` |
| Parser processes | Parse recipes in parallel, then exit | |
| Worker | `bitbake-worker`: starts one child process for each task | |
| Task process | Parses its recipe again, then runs one task | `${T}/log.do_<task>`, `${T}/run.do_<task>` |

The client talks to the server through the socket `bitbake.sock` in the build directory. One server handles one build directory and one command at a time. After the build, the server stays in memory for a while, so the next command starts faster. `bitbake --kill-server` stops it.

There is one worker for normal tasks. BitBake starts a second one, under `pseudo`, when a task needs the `fakeroot` environment (Section 7.5). A build with several configurations has its own workers for each of them.

The class diagram shows the main objects in the server.

```mermaid
classDiagram
    class BBCooker {
        +state
        +recipecaches
        +buildTargets(targets, task)
        +buildTaskData(...)
        +updateCache()
    }
    class TaskData {
        +taskentries
        +build_targets
        +run_targets
        +add_provider(...)
        +add_unresolved(...)
    }
    class TaskEntry {
        +tdepends
        +idepends
        +irdepends
    }
    class RunQueue {
        +state
        +execute_runqueue()
    }
    class RunQueueData {
        +runtaskentries
        +prepare()
    }
    class RunTaskEntry {
        +depends
        +revdeps
        +hash
        +unihash
        +weight
    }
    class RunQueueExecute {
        +stats
        +execute()
    }
    class RunQueueScheduler {
        +next()
    }
    BBCooker ..> TaskData : 1. creates
    BBCooker ..> RunQueue : 2. creates
    TaskData *-- TaskEntry
    RunQueue *-- RunQueueData : rqdata
    RunQueue *-- RunQueueExecute : rqexe
    RunQueueData ..> TaskData : reads
    RunQueueData *-- RunTaskEntry
    RunQueueExecute *-- RunQueueScheduler
```

*Figure D7.1. Cooker, task data, and run queue.*

`TaskData` works with **recipes and names**: which recipe gives `virtual/kernel`? `RunQueueData` works with **tasks**: which tasks must finish before `busybox:do_compile`? The code is in `cooker.py`, `taskdata.py`, and `runqueue.py` in `bitbake/lib/bb/`.

```mermaid
sequenceDiagram
    participant U as Client
    participant C as Cooker
    participant T as TaskData
    participant Q as RunQueue
    participant W as Worker
    U->>C: buildTargets(training-image, build)
    C->>C: Load the cache, parse what changed
    C->>T: Find providers for the target
    T->>T: Repeat for DEPENDS and RDEPENDS
    C->>Q: Create the run queue
    Q->>Q: Build the task graph, compute hashes
    Q->>Q: Check stamps and shared state
    loop Until all tasks are done
        Q->>W: runtask
        W->>W: Fork, parse the recipe, run the task
        W-->>Q: Exit code
        Q-->>U: Events: started, succeeded, failed
    end
    C-->>U: BuildCompleted, tasks summary
```

*Figure D7.2. Life of a `bitbake <target>` command.*

## 7.2 Provider selection: `PROVIDES`, `PREFERRED_PROVIDER`, `PREFERRED_VERSION`, and `DEFAULT_PREFERENCE`

Dependencies use names, and several recipes can provide the same name. A recipe always provides its own `PN`. It can add others with `PROVIDES`, usually with the prefix `virtual/`:

```bitbake
# In the recipe of a vendor kernel
PROVIDES += "virtual/kernel"

# In the machine file
PREFERRED_PROVIDER_virtual/kernel ?= "linux-acme"
PREFERRED_VERSION_linux-acme ?= "6.12%"
```

BitBake makes two choices.

**Which version of a recipe?**

1. `PREFERRED_VERSION` decides if a recipe matches it. The search covers all layers. `%` at the end matches any text.
2. Otherwise, BitBake looks only at the layer with the highest priority that has the recipe.
3. In this layer, the highest `DEFAULT_PREFERENCE` wins. The default is 0. A recipe with `DEFAULT_PREFERENCE = "-1"` is available, but is chosen only on request.
4. With equal preference, the highest version wins.

Step 2 often surprises: version 1.2 in a layer of priority 10 wins over version 2.0 in a layer of priority 5.

If `PREFERRED_VERSION` matches nothing, BitBake prints `preferred version ... not available`, lists the versions that exist, and continues with steps 2 to 4. `REQUIRED_VERSION` has the same syntax, but stops the build instead.

**Which recipe for a name?** `PREFERRED_PROVIDER_<name>` decides. Without it, and with several candidates, BitBake prints a note and picks one. Always set the preference for a `virtual/` name. The runtime equivalent is `PREFERRED_RPROVIDER_<name>`, for packages.

To see the result:

```bash
bitbake-layers show-recipes "linux-*"
bitbake -s | grep busybox          # versions: latest and preferred
bitbake-getvar PREFERRED_PROVIDER_virtual/kernel
```

## 7.3 Dependency types: `DEPENDS`, `RDEPENDS`, `[depends]`, `[rdepends]`, `[deptask]`, `[rdeptask]`, and `[recrdeptask]`

`DEPENDS` and `RDEPENDS` are relations between recipes and packages. They have no effect on tasks by themselves. Flags turn them into edges of the task graph.

| Declaration | The task waits for | Example in OE-Core |
|---|---|---|
| `addtask B after A` | Task `A` of the same recipe | `do_compile` after `do_configure` |
| `[deptask] = "X"` | Task `X` of each recipe in `DEPENDS` | `do_prepare_recipe_sysroot` waits for `do_populate_sysroot` |
| `[rdeptask] = "X"` | Task `X` of the recipes that provide its `RDEPENDS` and `RRECOMMENDS` | `do_package_qa` waits for `do_packagedata` |
| `[recrdeptask] = "X"` | Task `X` of the recipes in `DEPENDS` and `RDEPENDS`, and of every recipe that these tasks reach | `do_rootfs` waits for all packages |
| `[depends] = "recipe:X"` | Task `X` of one named recipe | `do_image_wic` waits for its host tools |
| `[rdepends] = "pkg:X"` | Task `X` of the recipe that provides a package | Rare |
| `[mcdepends]` | A task of another configuration | `mc:from:to:recipe:task` |

A line in a recipe therefore works in two steps. `DEPENDS = "zlib"` alone is only a name. `do_prepare_recipe_sysroot[deptask] = "do_populate_sysroot"`, set once in `staging.bbclass`, makes the headers and libraries of `zlib` available before `do_configure`.

```bitbake
# Sign the image with a tool from another recipe
do_sign[depends] += "acme-signer-native:do_populate_sysroot"
addtask sign after do_image_complete before do_build
```

Choose the narrowest type. `[recrdeptask]` starts with the direct build and runtime dependencies. From there, it follows the links between **tasks**, not every `DEPENDS` line: a recipe is included only if one of its tasks is already below the waiting task. The result can be ten edges or thousands.

> **Warning:** Tasks run in parallel. If a task reads a file made by another recipe, and no edge connects them, the build works or fails depending on timing. A failure that disappears on the second attempt is the typical sign.

Edges can form a loop. BitBake then stops before the first task, with `unbuildable tasks were found. These are usually caused by circular dependencies`, and prints the chain.

## 7.4 Run queue construction, schedulers, and `BB_NUMBER_THREADS`

To build the run queue, BitBake:

1. Creates one entry for each task of each selected recipe, with its dependencies.
2. Marks the tasks that the target needs and removes the others.
3. Checks for loops and computes a weight for each task.
4. Computes the task hashes, from the leaves up.
5. Looks for shared state objects. It runs the setscene tasks and marks what they make unnecessary (Chapter 9).
6. Runs the remaining tasks.

```mermaid
stateDiagram-v2
    [*] --> Waiting
    Waiting --> Skipped : stamp is current,<br/>or covered by sstate
    Waiting --> Buildable : all dependencies done
    Buildable --> Running : free slot, scheduler choice
    Running --> Complete : exit code 0, stamp written
    Running --> Failed : other exit code
    Skipped --> [*]
    Complete --> [*]
    Failed --> [*]
```

*Figure D7.3. Task life cycle.*

After a failure, BitBake waits for the running tasks and starts no new one. With `-k`, it continues with all tasks that do not depend on the failed one. Use `-k` for a nightly build, to see all failures at once.

`BB_NUMBER_THREADS` limits the number of tasks at the same time. `PARALLEL_MAKE` limits the jobs **in** one compile task. Both default to the number of CPU cores, so a host with 32 cores can have up to 32 × 32 compiler processes. Memory is then the usual limit:

```bitbake
# conf/site.conf for a host with 32 cores and 64 GB of memory
BB_NUMBER_THREADS = "16"
PARALLEL_MAKE = "-j 16"
```

Limit one type of task with the flag `[number_threads]`:

```bitbake
# Linking this package needs a lot of memory
do_compile[number_threads] = "2"
```

When several tasks can run, the **scheduler** chooses. `BB_SCHEDULER` accepts three names:

| Scheduler | Priority | Use |
|---|---|---|
| `basic` | Order of the task list | Debugging |
| `speed` | Tasks with the most work behind them | Default in BitBake |
| `completion` | Finish recipes that already started | Set by `rm_work`, to free the disk early |

The scheduler never changes the result of the build, only the order.

## 7.5 Task environment: filtered variables, network isolation, `fakeroot`, and `pseudo`

A task must give the same result on every host. BitBake therefore controls four inputs.

**Environment variables.** BitBake removes nearly everything from the environment of the user and keeps a short list, such as `HOME`, `PATH`, `USER`, and `SHELL`. A variable set in your shell does not reach the metadata. To let one in, name it:

```bash
export ACME_BUILD_TAG="rc3"
export BB_ENV_PASSTHROUGH_ADDITIONS="$BB_ENV_PASSTHROUGH_ADDITIONS ACME_BUILD_TAG"
bitbake training-image
```

The variable is then in the datastore, and changes the signature of the tasks that use it. The task process starts with an empty environment. It receives only the variables that the metadata exports.

**Host tools.** `PATH` holds the native sysroot and `tmp/hosttools/`. This folder has links to the host tools listed in `HOSTTOOLS`. Another program gives `command not found`, even if it is installed on the host. The fix is a `-native` dependency, not an addition to `HOSTTOOLS`.

**Network.** The worker starts each task in a separate network namespace without any interface. Only tasks with `do_<task>[network] = "1"` see the network. In OE-Core, `do_fetch` is the main one. A build system that downloads files in `do_compile` fails with a name resolution error. Do not add the flag: the download escapes the checksums and the mirror. Declare the files in `SRC_URI`.

> **Note:** The isolation needs unprivileged user namespaces, and hosts without them behave in two ways. If the host lets BitBake create the namespace but not use it, as the AppArmor restriction of Ubuntu does, the sanity check stops the build at startup with `User namespaces are not usable by BitBake` ([Section 3.1](../part-01-foundations/03-host-setup-first-build.md#31-host-requirements-supported-distributions-disk-ram-locale-and-user-namespaces)). If the kernel or the container refuses to create it, the worker writes only a debug message and runs the task **with** network access. A recipe can then work on this host and fail on another.

**Root privileges.** BitBake refuses to run as root, but packages contain files owned by root and device nodes. The keyword `fakeroot`, or the flag `[fakeroot] = "1"`, runs a task under `pseudo`. This tool intercepts file operations through `LD_PRELOAD` and stores owner, group, mode, and device numbers in a database in `${WORKDIR}/pseudo/`. For the task, `chown root:root` works. On the disk, the files still belong to you.

OE-Core sets the flag for `do_install` and `do_package` of target recipes, and for the image tasks. All tasks of a recipe share the same database, so the owners survive from `do_install` to `do_package`.

The weak point is a file that changes **outside** `pseudo`. If a normal process deletes a file and the file system reuses its inode, the database is wrong. `pseudo` then aborts with `path mismatch`. Read `${WORKDIR}/pseudo/pseudo.log`, and find the task that touches these files without `fakeroot`. Do not edit `${D}` by hand.

## 7.6 Pressure-based throttling: `BB_PRESSURE_MAX_CPU`, `BB_PRESSURE_MAX_IO`, and `BB_PRESSURE_MAX_MEMORY`

A fixed number of threads is always a compromise. Sixteen `do_configure` tasks leave the CPU idle, and sixteen link steps of large C++ programs exhaust the memory. The Linux kernel measures this directly as **pressure**: the time that tasks lose because a resource is busy.

```console
$ cat /proc/pressure/cpu
some avg10=12.45 avg60=8.10 avg300=3.92 total=184467440
full avg10=0.00 avg60=0.00 avg300=0.00 total=0
```

BitBake reads `total` from the `some` line, in microseconds, and computes its growth per second. When the growth is above the limit, BitBake starts no new task. Running tasks continue, and at least one always runs.

```bitbake
# conf/site.conf: values are microseconds of stall per second
BB_PRESSURE_MAX_CPU = "15000"
BB_PRESSURE_MAX_IO = "15000"
BB_PRESSURE_MAX_MEMORY = "5000"
```

There is no universal value. Start with a trial:

1. Run a typical build without limits, and record `total` each second.
2. Look at the value during the period in which the host responds badly.
3. Set the limit a little below, and compare the total build time.

A value below 1 is an error, and a value above 1000000 gives a warning because it has almost no effect. The limits help most on a host that runs several builds, because they react to the load of the other builds as well.

The kernel must have `CONFIG_PSI`, and the files must be readable. If not, BitBake prints a note and continues without limits. For such hosts, `BB_LOADFACTOR_MAX` sets a limit on the load average per CPU. BitBake ignores it when a pressure limit is active.

## 7.7 Reading graphs from `bitbake -g` and `taskexp`

`bitbake -g <target>` builds the graph and stops before the first task. It writes two files in the current folder:

| File | Content |
|---|---|
| `pn-buildlist` | One recipe name per line |
| `task-depends.dot` | One node per task, one line per dependency |

```text
"zlib.do_compile" [label="zlib do_compile\n:1.3.2-r0\n/path/zlib_1.3.2.bb"]
"zlib.do_compile" -> "zlib.do_configure"
```

An arrow means "needs". The graph of an image has thousands of nodes, so a drawing of it is not readable. Ask precise questions instead:

```bash
# Which recipes does the image need?
sort pn-buildlist | less

# What needs openssl directly?
grep -- '-> "openssl.do_populate_sysroot"' task-depends.dot

# Why is bluez5 in this build? (script in openembedded-core/scripts)
oe-depends-dot -k bluez5 -w task-depends.dot
```

The task explorer shows the same data in a window or in a terminal, with the dependencies and the reverse dependencies of a selected task:

```bash
bitbake -g -u taskexp training-image           # needs GTK 3
bitbake -g -u taskexp_ncurses training-image   # terminal
```

The graph contains no times. The `buildstats` class records them in `tmp/buildstats/<date>/`. The **critical path** is the chain of dependent tasks with the longest total time. No number of cores can make a build shorter than this chain. Lab 3 combines the two sources to find it. In many builds from source, the chain goes through the compiler and the C library, then through a few large recipes, and ends in the image tasks. Shared state removes most of it.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Nothing PROVIDES 'x'` | Missing layer, wrong name, or a skipped recipe | Read the reason below the message, then `bitbake-layers show-recipes x` |
| The wrong version is built | Layer priority wins over the version number | Set `PREFERRED_VERSION`, or remove the old recipe |
| A failure disappears on the second attempt | A dependency between tasks is missing | Find who creates the file, then add the narrowest edge |
| The compiler is killed, or the host freezes | Too many parallel jobs for the memory | Reduce `PARALLEL_MAKE`, or set pressure limits |
| `Could not resolve host` in `do_compile` | The build system downloads files | Declare them in `SRC_URI` |
| `pseudo` aborts with `path mismatch` | Files changed outside `pseudo` | Read `pseudo.log`, and correct the task |

## Summary

- The client shows events, the cooker plans, and workers run each task in a separate process.
- Layer priority comes before the version number. Set the preferences explicitly.
- `DEPENDS` and `RDEPENDS` become task dependencies through `[deptask]`, `[rdeptask]`, and `[recrdeptask]`.
- Tasks have a filtered environment, no network, and simulated root privileges.
- Tune `BB_NUMBER_THREADS` and `PARALLEL_MAKE` for the memory, and use pressure limits on shared hosts.
- `bitbake -g` gives the graph, `buildstats` gives the times, and the critical path needs both.

Practice with [Lab 3](../../labs/lab-03-task-graph/README.md).

## Review questions

1. Layer A has priority 10 and `foo` 1.2. Layer B has priority 6 and `foo` 2.0. Which version does BitBake build, and how do you select the other one?
2. What is missing if a recipe sets `DEPENDS = "bar"`, but its `do_fetch` task needs a tool from `bar-native`?
3. What is the difference between `[rdeptask]` and `[recrdeptask]`?
4. A colleague exports `CFLAGS` in the shell before `bitbake`, and nothing changes. Why?
5. A recipe fails in `do_compile` because it cannot download a file. Why is `do_compile[network] = "1"` a bad fix?
6. You double the number of cores, and the build time drops by only 5%. What do you look at?
