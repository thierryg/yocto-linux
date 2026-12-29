# Chapter 2. Yocto Project architecture and ecosystem

"Yocto" is an umbrella over several projects with separate repositories, maintainers, and version numbers. This chapter says who does what, how the metadata is organized, and how long each release is supported.

## Objectives

After this chapter, you can:

- Place any file you meet in BitBake, OE-Core, a BSP layer, or your own layer.
- Name the four kinds of metadata and what each one may decide.
- Follow a patch from the mailing list to a stable branch.
- Choose a release from its support window, and check that a set of layers matches.

## 2.1 Yocto Project, OpenEmbedded, OE-Core, BitBake, and Poky: who does what

| Name | What it is | Repository |
|---|---|---|
| BitBake | The task executor. It parses metadata, builds the task graph, and runs it. It knows nothing about Linux distributions | `bitbake` |
| OpenEmbedded | The community and the metadata model: recipes, classes, and layers | Several |
| OE-Core | The core layer (`meta`): toolchain, C library, base recipes, common classes, and QEMU machines | `openembedded-core` |
| Yocto Project | The umbrella project, hosted by the Linux Foundation. It funds infrastructure, tests, releases, and documentation | Several |
| Poky | The reference distro (`meta-poky`) that the project uses to test itself | `meta-yocto` |

```mermaid
flowchart TD
    subgraph YP["Released and tested together"]
        BB["bitbake<br/>task executor"]
        OE["openembedded-core<br/>layer meta: toolchain, base recipes,<br/>classes, QEMU machines"]
        MY["meta-yocto<br/>meta-poky: reference distro<br/>meta-yocto-bsp: reference boards"]
        WIC["wic<br/>disk image tool"]
        DOC["yocto-docs<br/>manuals"]
    end
    subgraph COM["Maintained by the community and vendors"]
        MOE["meta-openembedded<br/>meta-oe, meta-python,<br/>meta-networking, and more"]
        BSP["Vendor BSP layers"]
        SW["Software layers:<br/>updates, security, containers"]
    end
    PROD["Your product layers"]
    BB -->|parses| OE
    OE --> MY
    OE --> MOE
    OE --> BSP
    MOE --> SW
    BSP --> PROD
    SW --> PROD
    MOE --> PROD
    OE --> WIC
    DOC -.->|describes| BB
```

*Figure D2.1. Project repositories.*

Three common confusions:

- **Poky is not Yocto.** Poky is one distro. A product defines its own, for the reasons given in [Chapter 18](../part-04-layers-distro-machine-image/18-distro-configuration.md).
- **The `poky` repository is not Poky.** For years, this repository combined BitBake, OE-Core, `meta-yocto`, and the documentation in one tree. Its `master` branch stopped at 5.3. The distro continues in `meta-yocto`, and you now clone the parts separately, by hand or with `bitbake-setup`.
- **The version numbers differ.** Yocto Project 6.0 uses BitBake 2.18. BitBake branches carry a number (`2.18`), and the layers carry the codename (`wrynose`).

> **Legacy LTS (5.0):** The `scarthgap` branch of the `poky` repository still receives updates until the end of life of 5.0. Existing 5.0 products can keep the combined repository. Plan the change to separate repositories as the first step of a migration.

## 2.2 The metadata model: recipes, classes, configuration, and layers

BitBake reads four kinds of files. Each has a scope, and most design errors come from putting a decision in the wrong one.

| Kind | Files | Scope | Typical content |
|---|---|---|---|
| Recipe | `.bb`, `.bbappend` | One piece of software | Sources, license, dependencies, build steps |
| Class | `.bbclass` | The recipes that inherit it, or all of them | Shared logic: `cmake`, `systemd`, `image` |
| Configuration | `.conf` | The whole build | Machine, distro, and local settings |
| Layer | A directory with `conf/layer.conf` | A set of the files above | One owner, one subject |

Three configuration axes stay independent. This independence lets one tree serve several products:

- `MACHINE` describes the hardware: tuning, kernel, bootloader, and storage format.
- `DISTRO` describes the policy: init system, C library, features, versions, and security flags.
- The **image** recipe selects the content: which packages for which product.

A quick test for a new setting: if it changes when the board changes, it belongs to the machine. If it must be the same on all boards, it belongs to the distro. If it differs between the development and the production image of the same board, it belongs to the image.

```bitbake
# conf/machine/acme-gw.conf: hardware
SERIAL_CONSOLES = "115200;ttyS2"

# conf/distro/acme.conf: policy
INIT_MANAGER = "systemd"

# recipes-acme/images/acme-image.bb: content
IMAGE_INSTALL:append = " acme-agent"
```

Layers stack on top of each other. A higher layer adds recipes, or changes lower ones with `.bbappend` files, without editing them.

![Layers from the core at the bottom to the product at the top, with the owner of each](../../illustrations/i2.1-layer-stack.svg)

*Figure I2.1. The layer stack.*

The golden rule follows: never edit a layer that you do not own. An edit in OE-Core or in a vendor layer is lost, or conflicts, at the next update. [Chapter 17](../part-04-layers-distro-machine-image/17-layer-design.md) shows how to structure your own.

## 2.3 Governance, contribution flow, and the Autobuilder

The Yocto Project is a Linux Foundation project with member companies. Technical decisions belong to technical steering committees, one for the Yocto Project and one for OpenEmbedded. Each repository has maintainers.

Contributions to the core repositories go through mailing lists, not through pull requests:

1. You send a patch to the list of the component: `openembedded-core@lists.openembedded.org` for OE-Core, or `bitbake-devel@lists.openembedded.org` for BitBake.
2. A tool named `patchtest` checks the format, and people review the content.
3. A maintainer collects patches in a test branch and runs them on the Autobuilder.
4. The patch enters `master`. From there, a fix can be backported to stable branches.

[Section 39.6](../part-09-production-maintenance/39-maintenance-migration.md#396-contributing-upstream-mailing-lists-b4-and-review) covers the practical side.

The **Autobuilder** is the public CI farm of the project. It builds images for the reference machines on many host distributions, boots them in QEMU, runs the test suites, and compares builds for reproducibility. It matters to you for three reasons:

- A release was built and tested on known configurations. The further you move from them, the more testing is yours.
- Its shared state is public. You can restore objects instead of building them ([Section 9.6](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#96-sharing-sstate-through-nfs-http-mirrors-and-cdns)).
- Its resource settings are in OE-Core, in the fragment `core/yocto-autobuilder/autobuilder-resource-constraints`. They are a good example for your own CI machines.

## 2.4 Release cadence, codenames, point releases, and LTS policy

- A **major release** appears about every six months, around April and October. Each has a number and a codename. Layers use the codename as branch name and in `LAYERSERIES_COMPAT`.
- A regular **stable** release receives fixes for about seven months, until shortly after the next one.
- An **LTS** release appears every two years and receives fixes for four years. Two LTS releases therefore overlap for about two years: this is your migration window.
- A **point release**, such as 6.0.5, is a tested state of the stable branch. Point releases have no fixed schedule.

```mermaid
gantt
    dateFormat YYYY-MM
    axisFormat %Y
    title Support windows, as of December 2026
    section LTS
    5.0 Scarthgap (LTS)   :s50, 2024-04, 2028-04
    6.0 Wrynose (LTS)     :s60, 2026-04, 2030-04
    section Stable, ended
    5.1 Styhead     :done, s51, 2024-09, 2025-04
    5.2 Walnascar   :done, s52, 2025-04, 2025-11
    5.3 Whinlatter  :done, s53, 2025-11, 2026-06
    section Stable, current
    6.1 Blacksail   :crit, s61, 2026-09, 2027-04
    section Your window
    Migrate from 5.0 to 6.0 :milestone, m1, 2026-04, 0d
    Overlap of the two LTS releases :mig, 2026-04, 2028-04
```

*Figure D2.2. Release and LTS calendar.*

The end dates of the ended stable releases are computed from the seven-month rule.

What a stable branch accepts is as important as its duration. Security fixes, bug fixes, and upgrades inside an upstream stable series are accepted. New features and general version upgrades are not. A backport must first be in `master`, and in the newer stable branches.

Consequences for a product:

- Follow the LTS branch, and take the point releases. Staying on 6.0.0 for four years gives you none of the support.
- For a new product, prefer the newest LTS. In December 2026, that is 6.0, with fixes until April 2030.
- A non-LTS release suits prototypes and early upstream work. In a product, it obliges you to migrate within months.
- The support covers the core repositories. Vendor and community layers have their own policy: check each one.

> **Note:** Dates move. Check the [releases page](https://www.yoctoproject.org/development/releases/) before you put a date in a contract.

## 2.5 Layer ecosystem: Layer Index, `meta-openembedded`, vendor BSP layers, and the Yocto Project Compatible program

Before you write a recipe, search for one. The [OpenEmbedded Layer Index](https://layers.openembedded.org/) lists layers, recipes, and machines by release branch.

**`meta-openembedded`** is a repository that contains several layers. The most used are `meta-oe`, `meta-python`, `meta-networking`, `meta-filesystems`, `meta-multimedia`, and `meta-webserver`. Add only the layers that you need: each one lengthens the parse, and each one is a source of changes.

**Vendor BSP layers** bring machines, kernels, boot firmware, and accelerated libraries. Their quality varies. Their branch often lags behind the core release by several months, so the vendor's calendar can decide your release.

**Software layers** cover a subject: `meta-virtualization` for containers, `meta-security` and `meta-selinux` for hardening, or `meta-rauc` for updates.

Check four points before you adopt a layer:

| Check | How |
|---|---|
| It supports your release | A branch with the codename, and `LAYERSERIES_COMPAT` in `conf/layer.conf` |
| It is maintained | Recent commits on this branch, and a maintainer named in the README |
| It has no side effect when it is only added | `yocto-check-layer` |
| Its dependencies are acceptable | `LAYERDEPENDS` in `conf/layer.conf` |

The third point is the idea behind the **Yocto Project Compatible** program. A compatible layer must not change a build until the user selects something from it, such as its machine, its distro, or a distro feature. The program has a questionnaire and a script, `yocto-check-layer`. Anyone can run the script, and you should run it on your own layers and on the vendor's. [Section 17.4](../part-04-layers-distro-machine-image/17-layer-design.md) explains its tests.

Match the branches: all layers of a build must support the same series. If one does not, BitBake stops:

```text
ERROR: Layer meta-acme is not compatible with the core layer which only supports
these series: wrynose (layer is compatible with scarthgap)
```

Do not only change `LAYERSERIES_COMPAT` to silence this error. The value is a statement by the maintainer that the layer was tested. In your own layer, change it as the first step of a migration, then fix what follows ([Chapter 39](../part-09-production-maintenance/39-maintenance-migration.md)).

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Layer ... is not compatible with the core layer` | Mixed release branches | Use the same codename in all layers |
| No update on `poky` `master` | The repository stopped being updated at 5.3 | Clone the repositories separately, or use `bitbake-setup` |
| Adding a layer changes unrelated recipes | Unconditional appends in the layer | Run `yocto-check-layer`, report it, or mask the append with `BBMASK` |
| A fix is in `master` but not in your branch | Nobody requested the backport | Send the backport to the stable branch, or carry the patch in your layer |
| A setting works on one board and breaks another | Policy placed in the machine, or hardware in the distro | Apply the test of Section 2.2 |

## Summary

- BitBake executes tasks, OE-Core provides the base metadata, Poky is a test distro, and the Yocto Project coordinates and releases them.
- Recipes, classes, configuration, and layers have different scopes. Machine, distro, and image stay independent.
- An LTS lasts four years and overlaps the next one by about two years. The overlap is the time to migrate.
- Check the branch, the activity, the side effects, and the dependencies of a layer before you add it.

Chapter 3 installs these repositories, and [Lab 1](../../labs/lab-01-first-build/README.md) uses them.

## Review questions

1. A colleague says "we use Poky 6.0". Which three pieces of information are missing to reproduce the build?
2. Where do you set the init system, the serial console, and the list of installed applications? Justify each choice.
3. A security fix is in OE-Core `master`. Describe its path to the 6.0 branch, and what you can do in the meantime.
4. A product starts in January 2027 with a 5-year support commitment. Which release do you choose, and when must the first migration be finished?
5. Why does a compatible layer avoid any effect when it is only added to `bblayers.conf`?
