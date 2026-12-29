# Chapter 18. Distro configuration

The distro is the policy of your product: the init system, the C library, the features, the versions, and the package format. This chapter shows how to write one, and how to give it to a team in a reproducible way.

## Objectives

After this chapter, you can:

- Explain why a product needs its own distro.
- Compute the effective value of `DISTRO_FEATURES`.
- Select the init system, C library, and package format.
- Pin versions and providers, and ship the distro with a `bitbake-setup` configuration.

## 18.1 Role of a distro, and why Poky is a reference and not a product base

`DISTRO` selects the file `conf/distro/${DISTRO}.conf`. BitBake parses it after `local.conf`, the configuration fragments, and the machine. Then it reads `conf/distro/defaultsetup.conf`, which supplies a default for each setting that the distro left open. An empty `DISTRO` value or `nodistro` uses only these defaults.

Poky is the distro that the Yocto Project uses to test itself. Do not ship it:

- Its features and versions serve the test matrix of the project, not your product, and they can change at each release.
- It selects SysVinit, while the OE-Core default in 6.0 is systemd.
- It identifies the device as Poky in `/etc/os-release` and in bug reports.
- It is not the place for your changes. Settings then accumulate in `local.conf`, which no one reviews and CI does not have.

A small distro file is enough to start:

```bitbake
# meta-acme/conf/distro/acme.conf

# --- Identity: used in /etc/os-release, /etc/issue, and the SDK ---
DISTRO = "acme"
DISTRO_NAME = "ACME Linux"
DISTRO_VERSION = "1.0.0"
MAINTAINER = "ACME Platform Team <platform@acme.example>"
SDK_VENDOR = "-acmesdk"

# --- Features ---
INIT_MANAGER = "systemd"
DISTRO_FEATURES_OPTED_OUT += "3g alsa bluetooth nfc opengl pulseaudio vulkan wayland wifi x11"

# --- Packages and versions ---
PACKAGE_CLASSES ?= "package_ipk"
PREFERRED_VERSION_linux-yocto ?= "6.18%"
```

You can also start with `require conf/distro/poky.conf` and override parts of it. This is quick, but each Poky change then reaches your product without a decision from you.

The name of the distro is also an override. `do_install:append:acme` applies only when `DISTRO = "acme"`. A family of distros can share an override through `DISTROOVERRIDES`:

```bitbake
# conf/distro/acme-factory.conf: manufacturing variant of acme
require conf/distro/acme.conf
DISTRO = "acme-factory"
DISTRO_NAME = "ACME Factory Linux"
DISTROOVERRIDES = "acme:acme-factory"
```

> **Note:** Distro overrides win over machine overrides, because they come later in `OVERRIDES`. A BSP cannot undo a value that the distro sets with `:acme`.

## 18.2 `DISTRO_FEATURES`, `DISTRO_FEATURES_DEFAULTS`, and `DISTRO_FEATURES_OPTED_OUT`

A distro feature states that the product supports something. Recipes react to it: they enable a configure option, add a dependency, or refuse to build. A feature does not install a package by itself.

Yocto 6.0 computes the value from three inputs:

```mermaid
classDiagram
    class out["DISTRO_FEATURES_OPTED_OUT : List"] {
        x11 wayland bluetooth
    }
    class defs["DISTRO_FEATURES_DEFAULTS : List"] {
        ipv4 ipv6 seccomp ...
        x11 wayland bluetooth ...
    }
    class own["DISTRO_FEATURES : List"] {
        value set by the distro
    }
    class init["INIT_MANAGER : systemd"] {
        appends systemd usrmerge
    }
    class eff["DISTRO_FEATURES : Effective value"] {
        ipv4 ipv6 seccomp ...
        systemd usrmerge
        + value set by the distro
    }
    out --> defs : filters
    own --> eff : kept
    defs --> eff : added
    init --> eff : added
```

*Figure D18.1. Effective feature set after defaults and opt-outs.*

The rules are:

1. BitBake keeps what you assign to `DISTRO_FEATURES`.
2. It appends each entry of `DISTRO_FEATURES_DEFAULTS` that is not in `DISTRO_FEATURES_OPTED_OUT`.
3. The init manager file appends its own features.

An assignment such as `DISTRO_FEATURES = "ipv4 usbhost"` therefore does **not** reduce the list. Only an opt-out removes a default. The value `*` opts out of all defaults, for a distro that wants to list everything itself:

```bitbake
DISTRO_FEATURES_OPTED_OUT = "*"
DISTRO_FEATURES = "acl ext2 ipv4 ipv6 seccomp xattr"
```

The explicit list is stable: a new default in a later release does not enter your product. The cost is that you must read the migration guide, because you also miss defaults that you would want.

An opt-out does not remove a feature that somebody set explicitly. To force a removal, use `DISTRO_FEATURES:remove`, but keep it for exceptional cases: no later file can add the feature again.

Check the result, and find who contributed:

```bash
# In the build directory
bitbake-getvar --value DISTRO_FEATURES
bitbake-getvar DISTRO_FEATURES_OPTED_OUT
```

Recipes declare what they need with the `features_check` class:

```bitbake
inherit features_check
REQUIRED_DISTRO_FEATURES = "systemd"
CONFLICT_DISTRO_FEATURES = "x11"
```

BitBake then skips the recipe and gives the reason, for example `missing required DISTRO_FEATURES`. If you see this message, first ask whether the product needs the recipe at all.

> **Legacy LTS (5.0):** The variables were `DISTRO_FEATURES_DEFAULT`, `DISTRO_FEATURES_BACKFILL`, and `DISTRO_FEATURES_BACKFILL_CONSIDERED`. Only the short backfill list was added to an explicit `DISTRO_FEATURES`; the rest of the defaults were not. The old names cause an error in 6.0. When you migrate a distro that assigns `DISTRO_FEATURES`, compare the effective values before and after.

## 18.3 `INIT_MANAGER`, C library, and package format

`INIT_MANAGER` selects a file `conf/distro/include/init-manager-<name>.inc`. The file sets the features and the runtime providers together, which avoids half-configured systems.

| Value | Init | Device manager |
|---|---|---|
| `systemd` | systemd | systemd-udevd |
| `sysvinit` | SysVinit | udev |
| `mdev-busybox` | BusyBox | mdev |

> **Legacy LTS (5.0):** The default was `none`, which gave SysVinit. In 6.0 the default is `systemd`. A distro that relied on the default must now set `INIT_MANAGER = "sysvinit"` to keep its behavior.

`TCLIBC` selects the C library. The default is `glibc`. The value `musl` gives a smaller library, but some software assumes glibc behavior, so test all your applications before you decide. The values `newlib`, `picolibc`, and `baremetal` serve microcontroller targets (Chapter 22). A change of C library changes the ABI, so BitBake rebuilds everything for the target.

`PACKAGE_CLASSES` selects the package format. The first entry builds the root filesystem.

| Class | Choose it when |
|---|---|
| `package_ipk` | You want a light package manager. This is the OE-Core default |
| `package_rpm` | You need RPM features or tooling. This is what Poky uses |
| `package_deb` | Your infrastructure is built around Debian packages |

If devices receive full images and no package manager, the format is invisible on the target. Keep one format only: each additional entry packages everything again.

## 18.4 Version pinning and preferred providers

The distro decides versions and implementations for the whole product:

```bitbake
# A version: "%" matches any suffix. Warns if it does not exist.
PREFERRED_VERSION_linux-yocto ?= "6.18%"

# A version that must exist. The build stops if it does not.
REQUIRED_VERSION_acme-protocol = "2.4.1"

# One implementation of a virtual target.
PREFERRED_PROVIDER_virtual/kernel ?= "linux-yocto"

# A runtime choice, used by package groups.
VIRTUAL-RUNTIME_base-utils-syslog = ""
```

Use `REQUIRED_VERSION` for a component whose version was certified or agreed. Use `PREFERRED_VERSION` when a missing version is only a surprise. Weak assignments with `?=` let a machine or a developer override a choice; a strong assignment documents that nobody should.

Do not pin everything. A stable branch gives you security fixes through small version updates, and a pin blocks them. Pin the kernel series, the components covered by a certification, and nothing else without a written reason.

For packages you never want in an image, `INCOMPATIBLE_LICENSE` and `PACKAGE_EXCLUDE` are more reliable than a review. The distro is the right place for both.

## 18.5 Shipping a distro with `bitbake-setup` configurations

A distro is useful only with the right layers at the right revisions. `bitbake-setup`, part of BitBake, reads one JSON file that describes the sources, the layers, and the choices left to the user:

```json
{
    "description": "ACME gateway, Yocto Project 6.0 'wrynose'",
    "sources": {
        "bitbake": {
            "git-remote": {
                "uri": "https://git.openembedded.org/bitbake",
                "branch": "2.18", "rev": "2.18"
            }
        },
        "openembedded-core": {
            "git-remote": {
                "uri": "https://git.openembedded.org/openembedded-core",
                "branch": "wrynose", "rev": "wrynose"
            }
        }
    },
    "bitbake-setup": {
        "configurations": [
            {
                "name": "acme-gateway",
                "description": "ACME gateway images",
                "bb-layers": ["openembedded-core/meta"],
                "bb-layers-file-relative": ["meta-acme"],
                "oe-fragments": ["distro/acme"],
                "oe-fragments-one-of": {
                    "machine": {
                        "description": "Target machines",
                        "options": [
                            { "name": "machine/qemuarm64", "description": "Emulated Arm64" }
                        ]
                    }
                }
            }
        ]
    },
    "version": "1.0"
}
```

- `sources` lists the Git repositories. `rev` accepts a branch, a tag, or a commit.
- `bb-layers` gives paths under the directory of downloaded layers. `bb-layers-file-relative` gives paths relative to the JSON file, for layers that live in the same repository.
- `oe-fragments` enables configuration fragments. The built-in `distro/acme` fragment sets `DISTRO` (Chapter 22).
- `oe-fragments-one-of` asks the user to choose.

A new developer then runs one command:

```bash
# In an empty working directory
bitbake-setup init /path/to/acme-gateway.conf.json
```

Later, `bitbake-setup status` reports whether the configuration or its sources changed, and `bitbake-setup update` applies the changes.

Use branches in the file for daily development. For a release, replace each `rev` with a commit hash and tag the file with the product version. The result plays the same role as the `setup-layers` script of Section 17.5, and also records the distro and the machine.

> **Legacy LTS (5.0):** `bitbake-setup` is not part of the BitBake version that 5.0 uses. Teams use `setup-layers`, a Git repository with submodules, or a third-party tool such as `repo` or `kas`.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| A feature is still active after `DISTRO_FEATURES = "..."` | The defaults are appended | Add it to `DISTRO_FEATURES_OPTED_OUT` |
| An error mentions a renamed `DISTRO_FEATURES_BACKFILL` variable | A layer written for an older release | Convert it to `DEFAULTS` and `OPTED_OUT` |
| A recipe is skipped, `missing required DISTRO_FEATURES` | The policy does not include the feature | Enable it in the distro, or remove the recipe from the image |
| The device boots with a different init system after an upgrade | The default of `INIT_MANAGER` changed | Set `INIT_MANAGER` in the distro |
| `preferred version ... not available` | The pinned version left the layer | Update the pin, or carry the recipe in your layer |
| A setting works for one developer only | It is in that person's `local.conf` | Move it to the distro |

## Summary

- A product has its own distro. Poky is a test reference.
- The effective `DISTRO_FEATURES` is your value, plus the defaults, minus the opt-outs, plus the features of the init manager.
- `INIT_MANAGER`, `TCLIBC`, and `PACKAGE_CLASSES` define the base of the system. Set the first explicitly.
- Pin a version only for a reason, and use `REQUIRED_VERSION` when a substitution is unacceptable.
- A `bitbake-setup` file, with commit hashes, makes the configuration of a release reproducible.

Practice with [Lab 8](../../labs/lab-08-layer-distro/README.md).

## Review questions

1. A distro sets `DISTRO_FEATURES = "ipv4"`. Is `x11` enabled in 6.0? Why?
2. What is the difference between opting out of a feature and removing it with `:remove`?
3. Give two reasons not to ship a product with `DISTRO = "poky"`.
4. When do you use `REQUIRED_VERSION` instead of `PREFERRED_VERSION`?
5. Your 5.0 distro does not set `INIT_MANAGER`. What happens when you move to 6.0?
