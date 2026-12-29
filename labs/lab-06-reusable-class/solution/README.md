# Lab 6. Solution

Files: [training-service.bbclass](classes-recipe/training-service.bbclass), [training-heartbeat_1.0.bb](recipes-training/training-heartbeat/training-heartbeat_1.0.bb), and [training-diskwatch_1.0.bb](recipes-training/training-diskwatch/training-diskwatch_1.0.bb). To use them:

```bash
rm -r $M/recipes-training/training-heartbeat $M/recipes-training/training-diskwatch
cp -r $LABS/lab-06-reusable-class/solution/classes-recipe \
      $LABS/lab-06-reusable-class/solution/recipes-training $M/
```

## Answers

1. The name, the summary, and the settings (`INTERVAL=30`, `THRESHOLD=90`). The restart policy is the same in both, but another daemon may need another one, so the class has a variable for it. The rest follows from the name.

2. The class is only useful in recipes, with `inherit`. In `classes-recipe/`, an `INHERIT` in a configuration file does not find it. `classes/` accepts both, and is a sign that nobody decided.

3. With this class name, the recipes do not parse any more: `EXPORT_FUNCTIONS` needs a function called `<class>_do_install`, and a shell function name cannot contain a dash. With the name `training_service`, the class parses, but `EXPORT_FUNCTIONS` only provides a default. Both recipes define `do_install`, so their function replaces the default, and the unit is not installed. The `systemd` class then stops the build, because `SYSTEMD_SERVICE` names a file that no package contains.

4. `addtask training_service after do_patch before do_install`. Without `before`, no build runs the task. `[cleandirs]` empties the directory, and `[dirs]` creates it and makes it the current directory. Without `[cleandirs]`, files from an earlier run could stay.

5. BitBake prints `Nothing PROVIDES 'training-heartbeat'`, followed by the reason: `training-heartbeat was skipped: TRAINING_SERVICE_EXEC must be an absolute path, not 'training-heartbeat'`. Other recipes still build. With `bb.fatal()`, the parsing stops with `Parsing halted due to errors`, and you cannot build `training-diskwatch` or anything else because of a mistake in a recipe that you do not need.

6. The task is a Python function that calls `d.getVar("TRAINING_SERVICE_SETTINGS")`. BitBake reads the source of the function and finds the names in such calls. The variable is therefore in the signature. A name that is computed at run time, such as `d.getVar("TRAINING_" + key)`, is not found, and needs `[vardeps]`.

## Design notes

- The class adds to `PACKAGE_BEFORE_PN` and `REQUIRED_DISTRO_FEATURES` with `+=`, so values from the recipe survive. A recipe that uses a plain `=` **after** `inherit` still removes them.
- `do_configure[noexec]` stays in the recipes. A daemon written in C uses the same class and has a real compile step.
- The settings package is a recommendation, not a dependency. A product can then replace it, with its own package or with `BAD_RECOMMENDATIONS`.
