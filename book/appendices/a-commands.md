# Appendix A. Command cheat sheet

This appendix lists the commands that surround `bitbake`. The options of `bitbake` itself, `bitbake-getvar`, `bitbake-diffsigs`, and the syntax of the metadata are on the [BitBake reference card](../../refcard/bitbake-refcard.md). All commands are those of release 6.0. Run a command with `--help` to see the options that are not listed here.

Unless a table says otherwise, run the commands in a shell where the build environment is loaded.

## Set up and configure a build

`bitbake-setup` works before the environment exists. It is in the `bin/` folder of the BitBake repository. See [Section 3.2](../part-01-foundations/03-host-setup-first-build.md#32-setup-with-bitbake-setup-configurations-sources-and-init-status-and-update) and [Section 18.5](../part-04-layers-distro-machine-image/18-distro-configuration.md#185-shipping-a-distro-with-bitbake-setup-configurations).

| Command | Effect |
|---|---|
| `bitbake-setup list` | List the available configurations |
| `bitbake-setup init` | Select a configuration, clone the layers, create the build directory |
| `bitbake-setup init --non-interactive <config> <options>` | Same, without questions. Use it in CI |
| `bitbake-setup init -L <source> <path>` | Use a local clone for one source |
| `bitbake-setup status` | Compare the setup with its configuration |
| `bitbake-setup update` | Synchronize the setup with its configuration |
| `bitbake-setup settings list` | List the settings, such as `top-dir-prefix` |
| `bitbake-setup install-buildtools` | Install host tools when the host is too old |

Outside a loaded environment, `status` and `update` also need `--setup-dir <path>`.

Configuration fragments ([Section 22.1](../part-04-layers-distro-machine-image/22-configuration-at-scale.md#221-built-in-and-custom-configuration-fragments-and-bitbake-config-build)):

| Command | Effect |
|---|---|
| `bitbake-config-build list-fragments` | List the fragments and the enabled ones |
| `bitbake-config-build enable-fragment <f>` | Enable one, for example `core/yocto/sstate-mirror-cdn` |
| `bitbake-config-build enable-fragment machine/<m>` | Select a machine with a built-in fragment |
| `bitbake-config-build disable-fragment <f>` | Disable one |

With `kas`, a tool that is separate from the project ([Section 3.3](../part-01-foundations/03-host-setup-first-build.md#33-alternatives-manual-clones-kas-repo-and-git-submodules)):

| Command | Effect |
|---|---|
| `kas checkout <file.yml>` | Clone the layers and write the configuration |
| `kas build <file.yml>` | Check out, then build the targets of the file |
| `kas shell <file.yml>` | Open a shell in the environment |
| `kas lock <file.yml>` | Write a lock file with the exact revisions |
| `kas-container build <file.yml>` | Same as `kas build`, in a container |

Separate several configuration files with a colon: `kas build base.yml:debug.yml`.

## Layers

| Command | Effect |
|---|---|
| `bitbake-layers show-layers` | Layers, paths, and priorities |
| `bitbake-layers show-recipes -i <class>` | Recipes that inherit a class |
| `bitbake-layers show-recipes -l <layer>` | Recipes of one layer |
| `bitbake-layers show-appends <recipe>` | Append files of a recipe |
| `bitbake-layers show-overlayed` | Recipes hidden by a layer of higher priority |
| `bitbake-layers show-cross-depends` | Dependencies between layers |
| `bitbake-layers show-machines` | Machines of the active layers |
| `bitbake-layers create-layer --add-layer <path>` | Create a layer and activate it |
| `bitbake-layers add-layer <path>` | Activate a layer |
| `bitbake-layers remove-layer <layer>` | Deactivate it |
| `bitbake-layers layerindex-fetch <layer>` | Fetch a layer and its dependencies from the Layer Index |
| `bitbake-layers create-layers-setup <dir>` | Write a script that reproduces the layers and revisions |
| `bitbake-layers save-build-conf <layer> <template>` | Save the build configuration as a template |
| `yocto-check-layer --machines <m> -- <layer>` | Check a layer ([Section 17.4](../part-04-layers-distro-machine-image/17-layer-design.md#174-validation-with-yocto-check-layer)) |

`yocto-check-layer --run-tests <test>` runs one test only.

## Recipes: `devtool` and `recipetool`

See [Chapter 15](../part-03-recipes-packaging/15-patches-devtool.md). `devtool` keeps its state in the `workspace/` layer of the build directory.

| Command | Effect |
|---|---|
| `devtool add <name> <url>` | Create a recipe from a source |
| `devtool modify <recipe>` | Extract the source in a Git tree, and build from it |
| `devtool modify --debug-build <recipe>` | Same, with debug optimization |
| `devtool build <recipe>` | Build the recipe |
| `devtool build-image <image>` | Build an image with the recipes of the workspace |
| `devtool deploy-target <recipe> root@<ip>` | Copy the installed files to a device |
| `devtool undeploy-target <recipe> root@<ip>` | Remove them |
| `devtool update-recipe <recipe>` | Turn commits into patches, keep the workspace |
| `devtool finish <recipe> <layer>` | Same, then leave the workspace |
| `devtool finish -N <recipe> <layer>` | Dry run |
| `devtool reset <recipe>` | Leave the workspace without changes to the layer |
| `devtool status` | List the recipes of the workspace |
| `devtool latest-version <recipe>` | Latest upstream version |
| `devtool check-upgrade-status <recipe>` | Compare with upstream |
| `devtool upgrade --version <v> <recipe>` | Upgrade the recipe and rebase its patches |
| `devtool find-recipe <recipe>` | Path of the recipe |
| `devtool edit-recipe <recipe>` | Open it in the editor |
| `devtool search <text>` | Search the available recipes |
| `devtool ide-sdk <recipe> <image>` | Configure an IDE ([Section 28.3](../part-06-application-development/28-debugging-profiling.md#283-devtool-ide-sdk-with-vs-code)) |

| Command | Effect |
|---|---|
| `recipetool create -o <file.bb> <url>` | Write a first recipe |
| `recipetool newappend <layer> <recipe>` | Create an empty append file in the right folder |
| `recipetool appendfile <layer> <target path> <file>` | Replace a file of the image |
| `recipetool appendsrcfile <layer> <recipe> <file>` | Add a file to the sources |
| `recipetool setvar <file.bb> <VAR> <value>` | Change a variable |

## Packages, history, and dependencies

`oe-pkgdata-util` reads `tmp/pkgdata/`, so it knows only the packages that you built ([Section 13.8](../part-03-recipes-packaging/13-packaging.md#138-queries-with-oe-pkgdata-util)).

| Command | Shows |
|---|---|
| `oe-pkgdata-util list-pkgs -p <recipe>` | Packages of a recipe |
| `oe-pkgdata-util list-pkg-files <pkg>` | Files of a package |
| `oe-pkgdata-util list-pkg-files -p <recipe>` | Files of all packages of a recipe |
| `oe-pkgdata-util find-path '<glob>'` | Package that holds a file |
| `oe-pkgdata-util lookup-recipe <pkg>` | Recipe of a package |
| `oe-pkgdata-util lookup-pkg <pkg>` | Final name, for example after a rename for a library |
| `oe-pkgdata-util package-info <pkg>` | Version, recipe, and size |
| `oe-pkgdata-util read-value <VAR> <pkg>` | One value, such as `PKGSIZE` |

| Command | Use |
|---|---|
| `buildhistory-diff` | Changes between the last two builds ([Section 29.2](../part-07-quality-ci/29-build-quality.md#292-buildhistory-and-output-comparison-between-builds)) |
| `buildhistory-diff -a build-minus-3 HEAD` | All changes since an older build |
| `oe-depends-dot -k <recipe> -w task-depends.dot` | Why a recipe is built, after `bitbake -g` |
| `oe-depends-dot -k <recipe> -d task-depends.dot` | What it depends on |
| `list-packageconfig-flags.py` | `PACKAGECONFIG` options of all recipes. In `scripts/contrib/` |

## Run and test

`runqemu` options are words without dashes, in any order ([Section 3.5](../part-01-foundations/03-host-setup-first-build.md#35-first-image-for-qemuarm64-then-boot-with-runqemu)).

| Command or option | Effect |
|---|---|
| `runqemu <image> ext4.zst snapshot` | Choose the image and the format. Do not add the machine name if a `machine/...` fragment is enabled: BitBake then stops with an error |
| `nographic` | Console in the terminal. Leave with Ctrl-A, then X |
| `slirp` | User-mode network, without root |
| `snapshot` | Do not write to the image. Required for a compressed image (`.zst`), the default of the QEMU machines |
| `kvm` | Hardware acceleration, for x86 on x86 |
| `qemuparams="-m 1024"` | Extra options for QEMU |
| `bootparams="<text>"` | Extra kernel parameters |
| `sudo runqemu-gen-tapdevs <gid> <count>` | Create tap interfaces once, for use without `sudo` |

| Command | Effect |
|---|---|
| `bitbake -c testimage <image>` | Run the runtime tests ([Section 30.2](../part-07-quality-ci/30-automated-testing.md#302-testimage-on-qemu-and-on-hardware)) |
| `bitbake -c testsdk <image>` | Test the SDK |
| `ptest-runner -l`, `ptest-runner <pkg>` | On the target: list or run the package tests |
| `resulttool report <testresults.json>` | Summary |
| `resulttool regression <base> <new>` | Differences between two runs |
| `resulttool junit <testresults.json>` | Result for a CI system |
| `oe-selftest -l`, `oe-selftest -r <test>` | List or run the tests of the build system |
| `oe-debuginfod` | Serve debug information to `gdb` ([Section 28.1](../part-06-application-development/28-debugging-profiling.md#281-debug-packages--dbg-splitting-and-debuginfod)) |

## Disk images

`wic` is a separate project in 6.0. Outside BitBake, run it through its native sysroot ([Section 21.3](../part-04-layers-distro-machine-image/21-wic-storage-layout.md#213-fileswic-for-kickstart-files-scriptslibwicpluginssource-for-plugins-and-the-split-of-wic-from-oe-core)):

```bash
bitbake wic-tools
bitbake wic-native -c addto_recipe_sysroot
oe-run-native wic-native wic create test.wks -e acme-image -o /tmp/disk
```

| Command, after `oe-run-native wic-native` | Effect |
|---|---|
| `wic list images` | Kickstart files that `wic` finds |
| `wic list source-plugins` | Source plugins |
| `wic create <file.wks> -e <image> -o <dir>` | Create an image from an existing build |
| `wic ls <image>` | Partitions |
| `wic ls <image>:1/` | Files of partition 1 |
| `wic cp <file> <image>:1/` | Copy a file into a partition |
| `wic rm <image>:1/<file>` | Delete it |

`bmaptool copy <image.wic.gz> /dev/<device>` writes an image with its block map. Check the device name twice: the command overwrites it.

## Signatures, shared state, and servers

| Command | Effect |
|---|---|
| `bblock <recipe>` | Lock the signatures of a recipe during local work |
| `bblock -r <recipe>` | Unlock. Without a recipe, unlock all |
| `sstate-cache-management.py --cache-dir <dir> --remove-duplicated -n` | Show what a cleanup deletes. Remove `-n` to do it ([Section 9.8](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#98-cache-pruning-and-sizing)) |
| `bitbake-hashserv --bind ws://:8686 --database hashserv.db` | Start a hash equivalence server |
| `bitbake-hashserv --anon-perms @read` | Anonymous clients can only read |
| `bitbake-hashclient --address <address> stats` | Statistics of a server |
| `bitbake-hashclient --address <address> ping` | Check the connection |
| `bitbake-hashclient --address <address> gc-mark <mark>` | Mark entries to keep. `gc-sweep` deletes the others |
| `bitbake-prserv --start --host <ip> --port 8585` | Start a PR server |

## Build performance

The first two commands are in `openembedded-core/scripts/`. See [Section 38.1](../part-09-production-maintenance/38-performance.md#381-measuring-first-buildstats-and-pybootchartgui).

| Command | Effect |
|---|---|
| `buildstats-summary --sort duration --shortest 60` | Longest tasks of the last build |
| `buildstats-diff --diff-attr walltime <old> <new>` | Compare two builds |
| `pybootchartgui.py -f svg -o <out> <buildstats dir>` | Chart of the build |
| `scripts/tiny/ksize.py`, `scripts/tiny/dirsize.py` | Size of a kernel or of a root filesystem |

## Contribution

| Command | Effect |
|---|---|
| `patchtest` | Check a patch with the rules of the mailing list |
| `b4 prep -n <topic> -f <base>` | Start a series |
| `b4 send --reflect` | Send it to yourself. `b4 send` publishes it ([Section 39.6](../part-09-production-maintenance/39-maintenance-migration.md#396-contributing-upstream-mailing-lists-b4-and-review)) |
| `convert-spdx-licenses.py`, in `scripts/contrib/` | Convert old license names |
