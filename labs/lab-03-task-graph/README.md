# Lab 3. Explore the task graph

You connect tasks with each type of dependency, read the result in the graph, and then find the chain of tasks that limits the build time of an image.

| | |
|---|---|
| **Chapter** | [Chapter 7](../../book/part-02-bitbake-internals/07-execution-engine.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory that builds an image |
| **Result** | Critical path of an image identified |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

## Step 1. Install the recipe

```bash
export LABS=/path/to/labs
bitbake-layers show-layers | grep meta-training ||
    bitbake-layers add-layer $LABS/meta-training
cp -r $LABS/lab-03-task-graph/starter/recipes-lab03 $LABS/meta-training/
```

`graph-probe` has `DEPENDS = "zlib"` and `RDEPENDS:${PN} = "training-hello"`. It adds five tasks that do almost nothing. Each one uses another type of dependency.

## Step 2. Predict the edges

Read `graph-probe_1.0.bb`, and complete this table on paper:

| Task | Declaration | Waits for |
|---|---|---|
| `do_probe` | `after do_compile` | |
| `do_probe_build` | `[deptask]` | |
| `do_probe_run` | `[rdeptask]` | |
| `do_probe_named` | `[depends]` | |
| `do_probe_all` | `[recrdeptask]` | |

Then compare with the graph:

```bash
for t in probe probe_build probe_run probe_named probe_all; do
    bitbake -g graph-probe -c $t > /dev/null
    echo "== do_$t"
    grep "^\"graph-probe.do_$t\" ->" task-depends.dot
done
```

`bitbake -g` writes `task-depends.dot` in the current folder and runs no task.

**Question 1.** Which of the five tasks has the most edges? Where do the recipes that are not in `DEPENDS` or `RDEPENDS` come from?

**Question 2.** Run `bitbake -g graph-probe` without `-c`. None of the probe tasks is in the graph. Why?

## Step 3. Create a loop

Add this line at the end of `graph-probe_1.0.bb` in `meta-training`:

```bitbake
addtask probe before do_configure
```

```bash
bitbake -g graph-probe
```

**Question 3.** Which tasks form the loop, according to the message? Remove the line afterward.

## Step 4. Explore the graph of the image

```bash
bitbake -g training-image
wc -l pn-buildlist
python3 $LABS/lab-03-task-graph/critical-path.py task-depends.dot
```

The script gives each task the weight 1 and prints the longest chain.

Ask why a recipe is in the build:

```bash
oe-depends-dot -k bluez5 -w task-depends.dot
bitbake -g -u taskexp_ncurses training-image     # leave with q
```

**Question 4.** Why is the longest chain by number of tasks not the chain that limits the build time?

## Step 5. Find the critical path

The `buildstats` class is active by default. It records the duration of each task in `tmp/buildstats/`. Use the first build of Lab 1 if you still have it. Otherwise, build again without shared state for the course recipes only:

```bash
bitbake -c cleansstate training-hello
bitbake training-image
stats=$(ls -d tmp/buildstats/*/ | tail -1)
bitbake -g training-image
python3 $LABS/lab-03-task-graph/critical-path.py task-depends.dot --buildstats "$stats"
```

The script now adds the real times and leaves out tasks that did not run.

**Question 5.** What is the ratio between the total task time and the critical path? What does it say about the number of cores that this build can use?

**Question 6.** Which single task would you shorten first, and how?

## Check your work

```bash
$LABS/lab-03-task-graph/verify.sh
```

## Clean up

```bash
rm -r $LABS/meta-training/recipes-lab03
rm -f task-depends.dot pn-buildlist
```
