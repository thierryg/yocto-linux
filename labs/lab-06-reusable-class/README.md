# Lab 6. Write a reusable class

Two recipes package small daemons, with the same code in both. You move this code to a class, and you prove that the packages did not change.

| | |
|---|---|
| **Chapter** | [Chapter 12](../../book/part-03-recipes-packaging/12-classes.md) and [Chapter 13](../../book/part-03-recipes-packaging/13-packaging.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 5](../lab-05-recipe/README.md): the shared layer is in your build |
| **Result** | One class used by two recipes |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

## Step 1. Build the starting point

```bash
export LABS=/path/to/labs
M=$LABS/meta-training
cp -r $LABS/lab-06-reusable-class/starter/recipes-training/. $M/recipes-training/
bitbake training-heartbeat training-diskwatch
for p in training-heartbeat training-diskwatch; do
    oe-pkgdata-util list-pkg-files -p $p
done > before.txt
cat before.txt
```

`training-heartbeat` writes a line to the journal at a fixed interval. `training-diskwatch` warns when the root file system fills up. Each recipe also makes a `-settings` package, so that a product can replace the default values.

```bash
diff $M/recipes-training/training-heartbeat/training-heartbeat_1.0.bb \
     $M/recipes-training/training-diskwatch/training-diskwatch_1.0.bb
diff $M/recipes-training/training-heartbeat/files/training-heartbeat.service \
     $M/recipes-training/training-diskwatch/files/training-diskwatch.service
```

**Question 1.** What is really different between the two recipes? This list is the interface of your class.

## Step 2. Design the class

Write `$M/classes-recipe/training-service.bbclass`. A recipe that uses it looks like this:

```bitbake
SRC_URI = "file://training-heartbeat.sh"

inherit allarch training-service

TRAINING_SERVICE_SETTINGS = "INTERVAL=30"

do_install() {
    install -D -m 0755 ${S}/training-heartbeat.sh ${D}${bindir}/training-heartbeat
}
```

The class must:

- Generate the unit and the settings file in a custom task, from variables with the prefix `TRAINING_SERVICE_`.
- Give a default to each variable, so that a simple recipe sets one or none.
- Install both files after the `do_install` of the recipe.
- Create the `${PN}-settings` package, with its configuration file and its relation to the main package.
- Refuse a relative path in `TRAINING_SERVICE_EXEC`.

**Question 2.** Why is `classes-recipe/` the right directory?

**Question 3.** The class uses `do_install:append()`. What happens with `EXPORT_FUNCTIONS do_install` instead?

**Question 4.** Which two positions does `addtask` need, and which flags does the task need so that it starts from an empty directory?

## Step 3. Convert the recipes

Shorten both recipes, and delete the `.service` and `.default` files that the class now generates. Then compare:

```bash
bitbake training-heartbeat training-diskwatch
for p in training-heartbeat training-diskwatch; do
    oe-pkgdata-util list-pkg-files -p $p
done > after.txt
diff before.txt after.txt && echo "same packages"
```

## Step 4. Test the interface

Add this line to `training-heartbeat_1.0.bb`, and build the recipe:

```bitbake
TRAINING_SERVICE_EXEC = "training-heartbeat"
```

**Question 5.** What does BitBake print? Now replace `bb.parse.SkipRecipe` with a call to `bb.fatal()` in the class, and build `training-diskwatch`, which has no error. What do you see? Restore the class and the recipe.

**Question 6.** Change `INTERVAL=30` to `INTERVAL=10` in the recipe, and build again. Your task runs without any `[vardeps]` flag. Why?

## Step 5. Run the services

```bash
echo 'IMAGE_INSTALL:append = " training-heartbeat training-diskwatch"' >> conf/local.conf
bitbake training-image
runqemu training-image nographic slirp snapshot
```

On the target:

```bash
systemctl is-active training-heartbeat training-diskwatch
journalctl -u training-heartbeat --no-pager
cat /etc/default/training-heartbeat
```

## Check your work

```bash
$LABS/lab-06-reusable-class/verify.sh
```

Compare your class with the [solution](solution/README.md).

## Clean up

```bash
sed -i '/training-heartbeat/d' conf/local.conf
rm -f before.txt after.txt
rm -r $LABS/meta-training/recipes-training/training-heartbeat \
      $LABS/meta-training/recipes-training/training-diskwatch \
      $LABS/meta-training/classes-recipe
```
