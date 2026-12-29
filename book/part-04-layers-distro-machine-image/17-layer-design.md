# Chapter 17. Layer design

A layer is the unit of ownership and reuse in a Yocto project. This chapter explains how BitBake orders layers, how to divide a product into layers, and how to prove that a layer does not disturb its neighbors.

## Objectives

After this chapter, you can:

- Write a `layer.conf` and explain each line.
- Decide whether a change belongs in a BSP, distro, or application layer.
- Predict which recipe and which append files BitBake uses when several layers compete.
- Validate a layer with `yocto-check-layer` and pin the revisions of a product.

## 17.1 `layer.conf`: `BBFILE_COLLECTIONS`, `BBFILE_PRIORITY`, `LAYERDEPENDS`, and `LAYERSERIES_COMPAT`

BitBake reads `conf/layer.conf` for each directory in `BBLAYERS`. This file is the only place where `LAYERDIR` is defined.

```bitbake
# meta-acme/conf/layer.conf

# Find conf/ and classes*/ files of this layer.
BBPATH .= ":${LAYERDIR}"

# Find the recipes and the append files.
BBFILES += "${LAYERDIR}/recipes-*/*/*.bb \
            ${LAYERDIR}/recipes-*/*/*.bbappend"

# Name the collection, and say which files belong to it.
BBFILE_COLLECTIONS += "meta-acme"
BBFILE_PATTERN_meta-acme = "^${LAYERDIR}/"
BBFILE_PRIORITY_meta-acme = "10"

# Declare what the layer needs, and which releases it supports.
LAYERVERSION_meta-acme = "1"
LAYERDEPENDS_meta-acme = "core"
LAYERSERIES_COMPAT_meta-acme = "wrynose"
```

| Variable | Effect | If it is wrong |
|---|---|---|
| `BBFILE_COLLECTIONS` | Adds the name used as a suffix by the other variables | Two layers with the same name stop the build |
| `BBFILE_PATTERN` | Regular expression that assigns a file to the collection | A warning reports that no file matched |
| `BBFILE_PRIORITY` | Orders recipes and append files between layers | Without it, BitBake uses the highest priority of the dependencies plus one |
| `LAYERDEPENDS` | Requires other collections, with an optional version | The build stops and names the missing layer |
| `LAYERSERIES_COMPAT` | Lists the release series the layer was tested with | A mismatch stops the build; an absent value gives a warning |

The name of the collection and the name of the directory are independent. For example, the directory `meta-oe` declares the collection `openembedded-layer`. Dependencies, and the overrides in this chapter, always use the collection name.

Set `LAYERSERIES_COMPAT` by hand, after a test. Copying the value of the core layer, with `${LAYERSERIES_COMPAT_core}`, would claim support for every future release. BitBake hides the values of the other layers while it parses a `layer.conf`, so this shortcut does not work.

> **Note:** `LAYERVERSION` is not a release number. Increase it only for an incompatible change that dependent layers must notice, and let them request it with `LAYERDEPENDS_x = "meta-acme (>= 2)"`.

## 17.2 Separation of BSP, distro, and application layers

Each configuration axis of a build has an owner: the machine describes hardware, the distro sets policy, and the image selects content. Layers follow the same division.

```mermaid
flowchart TB
    subgraph PROD["Product"]
        ACME["meta-acme<br/>distro, images,<br/>package groups"]
        APP["meta-acme-apps<br/>application recipes"]
    end
    subgraph HW["Hardware"]
        BSP["meta-acme-bsp<br/>machines, kernel config,<br/>device trees"]
        SOC["SoC vendor layer"]
    end
    subgraph COMMON["Community"]
        OE["meta-openembedded<br/>layers"]
        CORE["openembedded-core<br/>meta"]
    end
    ACME --> APP
    APP --> OE
    BSP --> SOC
    SOC --> CORE
    OE --> CORE
    ACME --> CORE
```

*Figure D17.1. Product layer architecture.*

Notice the missing arrow: the distro layer does not depend on the BSP layer. The build directory brings them together. This is what lets the same distro run on a new board, and lets the same board run a manufacturing test distro.

| Layer | Contains | Must not contain |
|---|---|---|
| BSP | `conf/machine/`, kernel and bootloader recipes, firmware, device trees | A distro, an init system choice, application packages |
| Distro | `conf/distro/`, package groups, images, policy append files | A machine, board-specific patches |
| Application | Recipes of your own software | Global configuration, changes to other people's recipes |

The rule for append files follows from the table. A layer may change a recipe it does not own, but the change must be conditional on something that the user of the layer selected:

```bitbake
# In a distro layer: active only when DISTRO = "acme".
do_install:append:acme() {
    echo "Property of ACME." >> ${D}${sysconfdir}/issue
}

# In a BSP layer: active only for this machine or this SoC family.
SRC_URI:append:acme-gateway = " file://0001-fix-watchdog.patch"
```

An unconditional append changes the build of everybody who adds the layer, even for an unrelated board. This is the most frequent defect in vendor layers.

## 17.3 `BBMASK`, `BBFILES_DYNAMIC`, and dynamic layers

An append file without a matching recipe is a fatal error: `No recipes in default available for: ...`. This becomes a problem when a layer wants to append a recipe of a layer that not every user has. `BBFILES_DYNAMIC` adds files only when a given collection is present:

```bitbake
# conf/layer.conf: <collection>:<files>
BBFILES_DYNAMIC += "\
    networking-layer:${LAYERDIR}/dynamic-layers/networking-layer/recipes-*/*/*.bbappend \
    openembedded-layer:${LAYERDIR}/dynamic-layers/openembedded-layer/recipes-*/*/*.bbappend \
"
```

By convention, the files go in `dynamic-layers/<collection>/`. The prefix `!` inverts the test: `!networking-layer:...` adds the files when the collection is absent. A dynamic layer is better than a hard dependency for optional integrations, and better than a comment that asks the user to delete a file.

> **Legacy LTS (5.0):** Some projects set `BB_DANGLINGAPPENDS_WARNONLY` to turn the error into a warning. Yocto 6.0 rejects this variable as removed, because it affected every layer. Use `BBFILES_DYNAMIC`.

`BBMASK` works in the other direction: it hides files that a layer provides. Each entry is a regular expression, searched in the full path of `.bb` and `.bbappend` files:

```bitbake
# conf/distro/acme.conf or local.conf
BBMASK += "/meta-vendor/recipes-graphics/"
BBMASK += "/meta-vendor/recipes-core/systemd/.*\.bbappend$"
```

Start an entry with `/` and the name of the layer, so that it matches one place only. An invalid expression is ignored, with a message, so read the output after you add one. A long `BBMASK` tells you that the vendor layer mixes concerns. Chapter 19 uses it as a quality indicator.

## 17.4 Validation with `yocto-check-layer`

`yocto-check-layer` tests that a layer is well-formed and, more important, that adding it does not change anything for people who do not use it.

```bash
# In a build directory that does NOT contain the layer in bblayers.conf,
# and with DISTRO not set to the distro under test
yocto-check-layer ../meta-acme
```

The script adds the layer itself and restores `bblayers.conf` at the end. It classifies the layer first: a `conf/machine/` directory means BSP, a `conf/distro/` directory means distro, and neither means software. A layer with both is rejected: `Can't be DISTRO and BSP type at the same time.`

| Test | What it requires |
|---|---|
| `test_readme` | A README with a maintainer, an email address, and instructions for patches |
| `test_security` | A `SECURITY` file, in the layer or at the top of its Git repository |
| `test_parse`, `test_show_environment`, `test_world` | All recipes parse, and the `world` target resolves |
| `test_patches_upstream_status` | Every patch has an `Upstream-Status` line |
| `test_layerseries_compat` | `LAYERSERIES_COMPAT` is set |
| `test_signatures` | No task signature of the existing recipes changes |

`test_signatures` is the valuable one. It records the signatures of all tasks, adds the layer, computes them again, and reports each difference. An append file without an override fails here. The output names the first changed task and runs the comparison that Chapter 9 explained.

A BSP layer gets additional tests. They check that the layer does not set `MACHINE`, and that two machines do not give different signatures to packages that share an architecture. A distro layer must not set `DISTRO`.

Useful options:

- `--dependency <path>` tells the script where to find the layers in `LAYERDEPENDS`.
- `--machines <list>` selects the machines to test in a BSP layer.
- `--run-tests <module.class.name>` runs one test again while you fix it.

`bitbake-layers create-layer` generates a layer that does not pass: it writes no `SECURITY` file. Lab 8 starts from there. Run the script in CI on each change to a layer; it needs no compilation.

## 17.5 Multi-product repository strategies and revision pinning

BitBake decides three things when several layers provide the same recipe: which version, which copy, and which append files.

```mermaid
flowchart TB
    A["Recipes with the same PN"] --> B{{"Version requested<br/>and found?"}}
    B -- yes --> C["That version, from the<br/>highest-priority layer<br/>that has it"]
    B -- no --> D["Highest version in the<br/>highest-priority layer"]
    C --> F["Selected .bb file"]
    D --> F
    F --> G["Matching .bbappend files,<br/>from the lowest to the<br/>highest priority"]
    G --> I["The last assignment wins"]
```

*Figure D17.2. Append and priority resolution.*

`REQUIRED_VERSION` or `PREFERRED_VERSION` requests a version.

Two consequences surprise people:

- Priority comes before version. A layer with priority 10 that carries `foo_1.0` hides `foo_2.0` of a layer with priority 5. Set `PREFERRED_VERSION_foo` to choose explicitly.
- Priority does not apply to `conf/` files and classes. BitBake finds these along `BBPATH`, so the order in `BBLAYERS` decides.

Inspect the result instead of guessing:

```bash
# In the build directory
bitbake-layers show-layers            # collections, paths, priorities
bitbake-layers show-overlayed         # recipes hidden by a higher priority
bitbake-layers show-appends base-files # append files, in order of application
```

There are three common ways to organize the repositories:

| Strategy | Strength | Weakness |
|---|---|---|
| One repository per layer, plus a manifest | Clear ownership; upstream layers stay untouched | A change across layers needs several reviews |
| One product repository with your own layers, plus a manifest for upstream | Atomic changes to your metadata | All products see the changes of the others |
| One repository that contains everything, including copies of upstream | One revision identifies the build | Updates and contributions to upstream are harder |

The second strategy is a good default for a team with a few related products. Whatever you choose, a release must record the exact revision of **every** layer. A branch name is not a revision: it moves.

`bitbake-layers` can record the current state:

```bash
# In the build directory: writes setup-layers and setup-layers.json
bitbake-layers create-layers-setup ../meta-acme/setup

# Later, on another host
./meta-acme/setup/setup-layers
```

The command requires every layer to be in a Git repository without uncommitted changes. The generated script clones each repository at the recorded revision, and needs only Python and Git. Yocto 6.0 also has `bitbake-setup`, which uses a configuration file for the sources, the layers, and the choice of machine and distro. Section 18.5 describes it.

Never edit a layer that you do not own. Use an append file for a small change and a copy of the recipe in your own layer for a large one, then send the change upstream so that you can delete it.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Layer x is not compatible with the core layer which only supports these series` | The layer was not updated for this release | Use the matching branch; edit `LAYERSERIES_COMPAT` only in your own layers, after a test |
| `No recipes in default available for:` and an append file | The recipe is absent or its version changed | Use `%` in the file name, or `BBFILES_DYNAMIC` |
| `Layer 'x' depends on layer 'y', but this layer is not enabled` | A dependency is missing from `bblayers.conf` | Add it with `bitbake-layers add-layer` |
| A new recipe version is ignored | A higher-priority layer has an older one | Run `bitbake-layers show-overlayed`, then set `PREFERRED_VERSION` |
| `yocto-check-layer` prints `Layer under test should not present in BBLAYERS` | The layer is already enabled | Remove it, or use a separate build directory |
| `test_signatures` fails | An unconditional append or a global setting in `layer.conf` | Add a distro, machine, or SoC override |

## Summary

- `layer.conf` names the collection, sets its priority, and declares its dependencies and supported series.
- BSP, distro, and application layers change for different reasons, so keep them separate.
- A layer must have no effect until the user selects its machine or distro. `yocto-check-layer` proves it.
- Priority selects a recipe before the version does. Append files apply from low to high priority.
- A product release records the exact revision of each layer.

Practice with [Lab 8](../../labs/lab-08-layer-distro/README.md).

## Review questions

1. Layer A (priority 6) provides `foo_3.0.bb` and layer B (priority 8) provides `foo_2.5.bb`. Which one does BitBake build, and how do you select the other?
2. Two layers have an append file that sets `EXTRA_OECONF` of the same recipe with `=`. Which value applies?
3. Your layer appends a recipe of `meta-networking`, but not every customer uses that layer. What do you write?
4. Why does `yocto-check-layer` refuse a layer that contains both `conf/machine/` and `conf/distro/`?
5. `test_signatures` fails for an append file in your distro layer. What is the usual fix?
