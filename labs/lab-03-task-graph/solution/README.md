# Lab 3. Solution

## Edges

| Task | Waits for |
|---|---|
| `do_probe` | `graph-probe.do_compile` |
| `do_probe_build` | `zlib.do_populate_sysroot` |
| `do_probe_run` | `training-hello.do_packagedata` |
| `do_probe_named` | `quilt-native.do_populate_sysroot` |
| `do_probe_all` | `do_populate_lic` of 13 recipes, among them `zlib`, `training-hello`, and `quilt-native` |

## Answers

**Question 1.** `do_probe_all`, with 13 edges in release 6.0.5. `[recrdeptask]` starts with `zlib` and `training-hello`, then follows the links between tasks. `do_populate_lic` waits for `do_patch`, which needs `quilt-native` and `patch-native`, and these need `autoconf-native`, `m4-native`, and others. The cross compiler and the C library are not in the list: `do_populate_lic` does not need them.

**Question 2.** They have no `before`, so no task depends on them. The default target, `do_build`, does not reach them.

**Question 3.** `do_probe`, `do_configure`, and `do_compile`. `do_probe` waits for `do_compile`, which waits for `do_configure`, which now waits for `do_probe`. BitBake prints `Dependency loop #1 found` and these three tasks.

**Question 4.** For the course image, the graph has about 360 recipes and 6200 tasks, and the longest chain has about 220 tasks. All tasks have the same weight in this count. A chain of fifty short tasks takes less time than one `do_compile` of a compiler.

**Question 5.** The ratio is the average number of tasks that could run at the same time with unlimited cores. If it is 6, a host that runs more than about six tasks gains little for this build. The number of jobs in one compile task, set by `PARALLEL_MAKE`, comes on top of it.

**Question 6.** The largest task on the path, because only tasks on this path shorten the build. The usual ways are a shared state cache that supplies the result, a smaller configuration of the recipe, and the removal of a dependency that is not necessary. After a change, measure again: another chain is now the longest.
