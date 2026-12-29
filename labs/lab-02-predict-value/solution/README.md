# Lab 2. Solution

The complete list is in [`predictions.txt`](predictions.txt).

## Values and rules

| Variable | Value | Rule |
|---|---|---|
| P01 | `one` | The first `?=` wins |
| P02 | `recipe` | The last `??=` wins |
| P03 | `inc` | The first `?=` wins, and `predict.inc` is read first |
| P04 | `two` | `+=` ignores the weak default and hides it |
| P05 | `v2` | `=` is expanded when the variable is read |
| P06 | `v1` | `:=` is expanded at its line |
| P07 | `first mid-last` | `=+` adds a space, `.=` does not |
| P08 | `three four two` | A later `=` replaces the value, but keeps the recorded `:append` |
| P09 | `b c d` | `:remove` runs last and removes every `a`, also the appended one |
| P10 | `usb-host` | `:remove` compares whole words |
| P11 | `board` | `qemuarm64` is stronger than `aarch64` in `OVERRIDES` |
| P12 | `base board` | `:append:qemuarm64` adds to the base value; `qemux86-64` is not active |
| P13 | `board` | `P13:qemuarm64` holds only the appended text, and replaces the base value |
| P14 | `board all` | The override selects the value first, then `:append` applies |
| P15 | `local` | `local.conf` is read before the recipe, so its `?=` wins |
| P16 | `recipe` | The recipe is read later, and its `=` replaces the value |
| P17 | `local` | An active override wins over every plain assignment, in any file |
| P18 | `recipe` | `?=` in the append file comes too late |
| P19 | `python` | `d.setVar()` drops the recorded `:append` |
| P20 | `bbappend python` | The anonymous function runs after the append file |
| P21 | `target` | `class-native` is not active in the base recipe |
| P21, native | `host` | `class-native` is active in the `native` variant |
| P22 | `${P_MISSING}/bin` | A reference to a missing variable stays as text |

## Answers

**Question 1.** `local.conf`, `predict_1.0.bb` with `predict.inc` at its `require` line, then `predict_1.0.bbappend`. The base configuration is complete before BitBake reads the first recipe.

**Question 2.** `+=` appears as an `append` at its position in the list, and works on the value at that moment. `:append` has its own entry. BitBake applies it when the variable is read, so `two` comes last although its line comes before `= "three"`.

**Question 3.** `P12:append:qemuarm64` belongs to `P12` and has a condition. `P13:qemuarm64:append` belongs to another variable, `P13:qemuarm64`, which has no value of its own. The result ` board` then replaces `base`.

**Question 4.** `d.setVar("P19", "python")` in the anonymous function removed it. `d.appendVar()` keeps what exists and adds text to it.

**Question 5.** The `pn-` entry and the class override differ: `pn-predict` and `class-target` become `pn-predict-native` and `class-native`. The second one changes `P21`. The entries for the operating system, the architecture, and the machine differ too, because a native recipe is built for the build host.

**Question 6.** The position in the file has no effect on overrides. Only the order of the names in `OVERRIDES` counts, and `qemuarm64` comes after `aarch64`.

**Question 7.** The first command finds everything in the cache, unless the metadata changed since the last command. After `touch`, BitBake parses only the recipe that reads `predict.inc`: the summary shows `1 parsed`. After the change in `local.conf`, the hash of the configuration is different, and BitBake parses all recipes.
