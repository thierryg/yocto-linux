# Lab 10. Solution

The complete layer is in [`meta-lab10`](meta-lab10). To use it instead of your own:

```bash
bitbake-layers add-layer $LABS/lab-10-kernel-module/solution/meta-lab10
```

## Answers

**Question 1.** The build does not fail. The audit reports only `CONFIG_WATCHDOG_SYSFS_ATTRS`, a symbol that does not exist. `CONFIG_SOFT_WATCHDOG` is fine, because the BSP already enables `CONFIG_WATCHDOG`. `CONFIG_SOFT_WATCHDOG_PRETIMEOUT` is lost, and nothing says so.

**Question 2.** `CONFIG_WATCHDOG_SYSFS_ATTRS` is a wrong name for `CONFIG_WATCHDOG_SYSFS`. `CONFIG_SOFT_WATCHDOG_PRETIMEOUT` exists, but it depends on `CONFIG_WATCHDOG_PRETIMEOUT_GOV`, which is off. The warning shows this under "Parent dependencies": `WATCHDOG_PRETIMEOUT_GOV [n]`. Add `CONFIG_WATCHDOG_PRETIMEOUT_GOV=y`.

**Question 3.** The module needs `do_shared_workdir`, which fills `kernel-build-artifacts` with the headers, the configuration, and the symbol versions of the kernel build. This directory is shared by all recipes and is not part of a shared state object. BitBake must therefore run the kernel compilation locally.

**Question 4.** It contains no file. It only depends on the module packages of the recipe. The full package name contains the kernel version and changes at each update. The short name is a virtual name that every version provides. The recipe must declare it in `RPROVIDES`, because the kernel recipe claims all names that begin with `kernel-module-`. Without this line, `do_rootfs` cannot find the package.

**Question 5.** In the kernel recipe, with an append file, or in the machine or distro configuration. The file in `modules-load.d` is written when the package of the module is created, which happens in the kernel recipe. A variable that is set in an image recipe is visible only in that recipe.

**Question 6.** The module is installed in the directory of the old kernel version, so the new kernel does not find it. If the version string is the same but the build differs, the kernel can refuse the module because of its version magic or its symbol versions. Always update the kernel and the external modules together.

## The fragment

```text
CONFIG_WATCHDOG=y
CONFIG_WATCHDOG_SYSFS=y
CONFIG_WATCHDOG_PRETIMEOUT_GOV=y
CONFIG_SOFT_WATCHDOG=m
CONFIG_SOFT_WATCHDOG_PRETIMEOUT=y
```

With `KMETA_AUDIT_WERROR = "1"`, the audit still passes, so a CI build can use this setting. The setting `KCONF_AUDIT_LEVEL = "2"` reports lost options of every class, but it adds those of the BSP itself, which you do not control.

A fragment that names each dependency explicitly is longer, but it does not depend on what the BSP enables today.

## The recipe

The three module variables use the name of the `.ko` file, with an underscore. The packages use a hyphen.

```bitbake
KERNEL_MODULE_AUTOLOAD += "training_beat"
KERNEL_MODULE_PROBECONF += "training_beat"
module_conf_training_beat = "options training_beat interval=2"
RPROVIDES:${PN} += "kernel-module-training-beat"
```
