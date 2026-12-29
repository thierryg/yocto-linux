# Lab 2. Predict the value

You read a small recipe, write down the final value of 22 variables, and let BitBake check your answers. Each wrong prediction points to a rule that will surprise you in a real layer.

| | |
|---|---|
| **Chapters** | [Chapter 5](../../book/part-02-bitbake-internals/05-metadata-language.md) and [Chapter 6](../../book/part-02-bitbake-internals/06-parsing-datastore.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a working build directory |
| **Result** | Predictions confirmed with `bitbake-getvar` |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course. The lab only parses metadata: it builds nothing.

## Step 1. Install the recipe

```bash
export LABS=/path/to/labs
bitbake-layers show-layers | grep meta-training ||
    bitbake-layers add-layer $LABS/meta-training
cp -r $LABS/lab-02-predict-value/starter/recipes-lab02 $LABS/meta-training/
cat $LABS/lab-02-predict-value/starter/local.conf.append >> conf/local.conf
cp $LABS/lab-02-predict-value/starter/predictions.txt .
bitbake-getvar MACHINE
```

`MACHINE` must be `qemuarm64`. Part C depends on it.

Five files set the variables: `predict.inc`, `predict_1.0.bb`, `predict_1.0.bbappend`, the end of `conf/local.conf`, and `conf/machine/qemuarm64.conf` with its includes, which set `OVERRIDES`.

## Step 2. Predict

Open the files in an editor, and fill in `predictions.txt`. Do not run BitBake yet.

| Part | Variables | Subject |
|---|---|---|
| A | P01 to P07 | Assignment operators |
| B | P08 to P10 | `:append` and `:remove` |
| C | P11 to P14 | Conditional overrides |
| D | P15 to P18 | Order of the files |
| E | P19 to P22 | Python, variants, and missing variables |

`P21` has two lines in the form: one for `predict`, and one for `predict-native`. The check ignores repeated spaces and spaces at the ends.

**Question 1.** In which order does BitBake read the four course files? Write the order before you start Part D.

## Step 3. Check

```bash
$LABS/lab-02-predict-value/verify.sh
```

The script compares your file with the values from `bitbake -e`. For each wrong line, look at the history of the variable:

```bash
bitbake-getvar -r predict P08
```

Correct the prediction only when you can name the rule. Repeat until all lines pass.

**Question 2.** What does the history of `P08` show for `:append`, compared with `+=`?

**Question 3.** `P13` and `P12` differ only in the order of `:append` and `:qemuarm64`. Explain the two results.

**Question 4.** The recipe sets `P19:append`, but the word `more` is not in the value. Which line removed it, and why does `P20` keep its value?

## Step 4. Look at the overrides

```bash
bitbake-getvar -r predict OVERRIDES
bitbake-getvar -r predict-native OVERRIDES
```

**Question 5.** Which entries differ between the two recipes? Which one changes `P21`?

**Question 6.** `P11` has a value for `aarch64` and one for `qemuarm64`, and the line for `aarch64` comes last in the file. Why does it not win?

## Step 5. Watch the parse cache

```bash
bitbake -p
touch $LABS/meta-training/recipes-lab02/predict/predict.inc
bitbake -p
echo 'LAB2_TEST = "1"' >> conf/local.conf
bitbake -p
sed -i '/^LAB2_TEST/d' conf/local.conf
```

**Question 7.** How many recipes does BitBake parse each time, and why?

## Check your work

`verify.sh` prints `23 of 23 predictions are correct` and exits with status 0.

## Clean up

```bash
rm -r $LABS/meta-training/recipes-lab02
sed -i '/# LAB2-BEGIN/,/# LAB2-END/d' conf/local.conf
rm predictions.txt
```
