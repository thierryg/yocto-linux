# Lab 4. Find an unexpected rebuild

A recipe rebuilds on every CI run, although nobody changes it. You find the variable that causes it, fix the recipe, and then watch hash equivalence stop a harmless change.

| | |
|---|---|
| **Chapter** | [Chapter 9](../../book/part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory that builds an image |
| **Result** | Faulty variable found with `bitbake-diffsigs` |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

## Step 1. Install the faulty recipe

Add the shared layer, then copy the append file of this lab into it:

```bash
export LABS=/path/to/labs
bitbake-layers add-layer $LABS/meta-training
cp $LABS/lab-04-unexpected-rebuild/starter/training-hello_1.0.bbappend \
   $LABS/meta-training/recipes-training/training-hello/
bitbake training-hello
```

The append file compiles a build ID into the program. CI sets the ID for each run.

## Step 2. Reproduce the problem

Simulate two CI runs:

```bash
echo 'TRAINING_BUILD_ID = "ci-1041"' >> conf/local.conf
bitbake training-hello
sed -i 's/ci-1041/ci-1042/' conf/local.conf
bitbake training-hello
```

**Question 1.** Compare the "Tasks Summary" lines of the two runs. How many tasks ran the second time, and which was the first?

## Step 3. Find the cause

```bash
bitbake-diffsigs -t training-hello do_compile
```

**Question 2.** Which line names the cause? Which other tasks changed only because `do_compile` changed?

## Step 4. Fix the recipe

The team has two requirements: the build ID must be readable on the target, and `training-hello` must not rebuild when the ID changes.

**Question 3.** Why does `do_compile[vardepsexclude] += "TRAINING_BUILD_ID"` meet the second requirement but break the first?

Write a fix that meets both. Then repeat Step 2 with the IDs `ci-1043` and `ci-1044`: the second run must not execute any task of `training-hello`.

## Step 5. Watch hash equivalence

Remove your ID from `conf/local.conf`. If your configuration inherits `rm_work`, remove it too for this lab: it deletes the work directories, so BitBake repeats all the tasks from `do_fetch` and hides the effect.

Add a second recipe, which links with the library of `training-hello`:

```bash
RECIPES=$LABS/meta-training/recipes-training
mkdir -p $RECIPES/training-greeter/files
cp $LABS/lab-04-unexpected-rebuild/starter/training-greeter_1.0.bb $RECIPES/training-greeter/
cp $LABS/lab-04-unexpected-rebuild/starter/greeter.c $RECIPES/training-greeter/files/
bitbake training-greeter
```

Now add a comment at the **end** of `greeting.c`, so that no line number changes:

```bash
echo "/* harmless change, $(date) */" >> $RECIPES/training-hello/files/greeting.c
bitbake training-greeter | tee end.log
grep -o 'training-greeter_1.0.bb:do_[a-z_]*' end.log
```

The date makes the comment unique. Without it, a second attempt could restore everything from shared state.

**Question 4.** `do_compile` of `training-hello` runs. Does `do_compile` of `training-greeter` run? Which of its tasks do run, and why?

Add another comment, this time at the **top** of the file, and build again:

```bash
sed -i "1i /* harmless change, $(date) */" $RECIPES/training-hello/files/greeting.c
bitbake training-greeter | tee top.log
grep -o 'training-greeter_1.0.bb:do_[a-z_]*' top.log
```

**Question 5.** The program does the same thing, but `training-greeter` is compiled this time. Which output of `training-hello` changed?

## Check your work

```bash
$LABS/lab-04-unexpected-rebuild/verify.sh
```

## Clean up

```bash
rm -f $LABS/meta-training/recipes-training/training-hello/training-hello_1.0.bbappend
rm -rf $LABS/meta-training/recipes-training/training-greeter
git -C $LABS checkout -- meta-training
sed -i '/TRAINING_BUILD_ID/d' conf/local.conf
```
