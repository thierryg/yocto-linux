# Chapter 32. License compliance

Every package in an image comes with conditions. This chapter shows how the build system records licenses, blocks the ones you refuse, and produces the texts and sources that you must deliver with a product.

> **Note:** This chapter describes engineering practice. It is not legal advice. Have a lawyer validate your policy, above all for copyleft licenses on locked devices.

## Objectives

After this chapter, you can:

- Write a correct `LICENSE` value and choose the right files for `LIC_FILES_CHKSUM`.
- Block a license for a product, and grant a documented exception for one package.
- Deliver the license texts and the corresponding source with a release.
- Tell which obligations a locked device makes hard to meet.

## 32.1 `LICENSE` syntax, `LIC_FILES_CHKSUM`, and SPDX expressions

`LICENSE` names the licenses of the source code of a recipe. The names are [SPDX identifiers](https://spdx.org/licenses/), and two operators combine them:

```bitbake
# &: all the licenses apply
LICENSE = "GPL-2.0-only & MIT"
# |: the recipient chooses one
LICENSE = "MIT | GPL-2.0-or-later"
# Parentheses group
LICENSE = "(MIT | Apache-2.0) & BSD-3-Clause"
```

`CLOSED` is not an SPDX identifier. It marks internal code: the build asks for no license file and collects no text. Any other name needs a text, found in `meta/files/common-licenses/`, in a directory added to `LICENSE_PATH`, or in the source tree through `NO_GENERIC_LICENSE`.

> **Next release (6.1):** `LICENSE` becomes a real SPDX license expression, with `AND` and `OR`. The parser converts the older syntax with a warning, and the script `scripts/contrib/convert-spdx-licenses.py` updates a layer. `CLOSED` is deprecated in favor of a custom `LicenseRef-` name with a real text. OE-Core 6.0 does not know these operators: keep `&` and `|` in a layer that must work with 6.0.

A package can have a narrower license than its recipe. This matters for the manifest of the image:

```bitbake
SUMMARY = "Sensor daemon and its client library"
LICENSE = "GPL-2.0-only & LGPL-2.1-or-later"

# One checksum per file that states a license. Part of a file is enough.
LIC_FILES_CHKSUM = "\
    file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263 \
    file://lib/sensor.c;beginline=1;endline=18;md5=2f1b6a2a7e7a4c1f5a0f8f0c1f3f8a11 \
    "

# What is really in each package
LICENSE:${PN} = "GPL-2.0-only"
LICENSE:${PN}-lib = "LGPL-2.1-or-later"
```

`LIC_FILES_CHKSUM` is a tripwire. When upstream changes the text, `do_populate_lic` reports that the checksum does not match, and somebody must read the difference before the upgrade goes on. Two rules make it useful:

- Point to the files that state the license **of this code**, not to a generic text from `COMMON_LICENSE_DIR`, unless the source has none.
- When the checksum changes, record the reason in the commit message, for example "copyright years updated". A silent change of the MD5 value defeats the check.

## 32.2 `INCOMPATIBLE_LICENSE` and its exceptions, and `LICENSE_FLAGS`

`INCOMPATIBLE_LICENSE` lists the licenses that must not reach the target. The policy belongs to the distro configuration:

```bitbake
# conf/distro/acme.conf
INCOMPATIBLE_LICENSE = "GPL-3.0* LGPL-3.0* AGPL-3.0*"
```

Only these three wildcards exist. Each one stands for the `-only` and `-or-later` variants. Another `*` or an obsolete name such as `GPLv3` stops the build.

The check works per package, not per recipe:

1. A package whose license is on the list is skipped, and the other packages of the recipe remain usable.
2. If all the packages of a recipe are affected, BitBake skips the recipe with `it has incompatible license(s)`.
3. When the image is assembled, a final check runs on the installed packages. It fails with `Some packages cannot be installed into the image because they have incompatible licenses`.

For an expression with `|`, the check looks for an acceptable choice. Native, cross, and SDK tools are not checked, because they do not ship. GCC under GPLv3 is therefore not a problem as a cross-compiler.

An exception names one package and one license:

```bitbake
# Approved by legal on 2026-03-04, reference LEG-118: debug image only
INCOMPATIBLE_LICENSE_EXCEPTIONS = "gdbserver:GPL-3.0-only gdbserver:LGPL-3.0-only"
```

The package is then installed, and the `license-exception` QA check reports it. Keep this message visible in CI.

`LICENSE_FLAGS` is a different tool. A recipe sets it when its use needs an explicit agreement, often for patents or a commercial contract rather than for copyright:

```bitbake
# In the recipe (from ffmpeg in OE-Core)
LICENSE_FLAGS = "commercial"

# In the distro: accept it for this recipe only
LICENSE_FLAGS_ACCEPTED = "commercial_ffmpeg"
```

`LICENSE_FLAGS_ACCEPTED = "commercial"` accepts the flag for every recipe, including one that somebody adds next year. Prefer the form with the recipe name.

```mermaid
flowchart TD
    A["New component"] --> B{{"License known and<br/>LICENSE correct?"}}
    B -->|No| C["Read the source files.<br/>Fix the recipe upstream"]
    C --> B
    B -->|Yes| D{{"LICENSE_FLAGS set?"}}
    D -->|Yes| E["Check contract and patents.<br/>Accept for this recipe"]
    D -->|No| F{{"In INCOMPATIBLE_LICENSE?"}}
    E --> F
    F -->|Yes| G{{"Another component,<br/>or not in the product?"}}
    G -->|Yes| H["Replace or remove it"]
    G -->|No| I["Legal review, then an<br/>exception for one package"]
    F -->|No| J{{"Copyleft?"}}
    I --> J
    J -->|Yes| K["Source archive, texts,<br/>and written offer"]
    J -->|No| L["License text and notices"]
```

*Figure D32.1. License decision for a new component.*

## 32.3 License manifests and deploying license texts

`do_populate_lic` collects the texts of each recipe in `tmp/deploy/licenses/`. The image adds its own directory, in `tmp/deploy/licenses/<architecture>/<image name>/`:

| File | Content |
|---|---|
| `license.manifest` | Package, version, recipe, and license of everything in the root file system |
| `image_license.manifest` | Components deployed next to it, such as the bootloader and the kernel |
| `package.manifest` | Names of the installed packages |

The first manifest does not list the bootloader. Teams that publish only this file forget GPL code.

Three ways to put the texts on the target:

| Setting | Result | Fits |
|---|---|---|
| `COPY_LIC_MANIFEST = "1"` | The manifest in `/usr/share/common-licenses/` | A device with a second delivery channel for the texts |
| `COPY_LIC_MANIFEST = "1"` and `COPY_LIC_DIRS = "1"` | The manifest and the texts of each package | A device with a user interface that shows them |
| `LICENSE_CREATE_PACKAGE = "1"` and the `lic-pkgs` image feature | A `-lic` package for each recipe | A device with a package manager |

When storage is short, publish the texts on a web page or in the printed documentation, if the licenses allow it. Generate that page from the same build as the image, or it soon describes another version.

## 32.4 Source delivery with `archiver`

Copyleft licenses require the source that corresponds to the binary: the upstream archive, your patches, and what is needed to build it. A link to the upstream project is rarely enough, because projects move and disappear.

The `archiver` class exports the sources during the build:

```bitbake
# conf/distro/acme.conf or a release fragment
INHERIT += "archiver"

# Upstream sources and patches as separate files
ARCHIVER_MODE[src] = "original"
# The recipe itself: it holds the build instructions
ARCHIVER_MODE[recipe] = "1"

# Default filter: GPL*, LGPL*, and AGPL*. Add the others that you need.
COPYLEFT_LICENSE_INCLUDE = "GPL* LGPL* AGPL* MPL*"
COPYLEFT_LICENSE_EXCLUDE = "CLOSED Proprietary"
# archiver also exports native tools by default
COPYLEFT_RECIPE_TYPES = "target"
```

The result is in `tmp/deploy/sources/`. The modes of `ARCHIVER_MODE[src]` are:

| Mode | Content | Remark |
|---|---|---|
| `original` | Downloaded files and patches | The easiest to audit |
| `patched` | Source tree after `do_patch` (default) | One archive, but the patches are merged |
| `configured` | Source tree after `do_configure` | Rarely needed |
| `mirror` | Layout that works as a source mirror | Lets the recipient rebuild with BitBake |

> **Warning:** The filter follows `LICENSE`. A `CLOSED` recipe that contains modified GPL code is not exported, and no tool will warn you. Test the filter with a list of packages that you expect.

The archive does not contain your layers. "Scripts used to control compilation and installation" are part of the source for the GPL, so publish the layers too, or an extract with the recipes, classes, and configuration that you used. Review them first: a recipe can contain an internal URL or a key.

The most convincing test is to rebuild. Give the archive to a colleague with a clean machine and no access to your network.

## 32.5 Copyleft obligations in practice, including GPLv3 on locked devices

| License family | Main obligations when you ship a device |
|---|---|
| MIT, BSD, Apache-2.0 | Copyright notice and license text. Apache-2.0 also: `NOTICE` file and a statement of changes |
| MPL-2.0 | Source of the modified files |
| LGPL-2.1 | Source of the library, and the user can replace it. Dynamic linking makes this simple |
| GPL-2.0 | Complete corresponding source of the program, with your changes |
| GPL-3.0, LGPL-3.0 | The same, plus "installation information" for user products |
| AGPL-3.0 | The same as GPL-3.0, also for users who access the program through a network |

The installation information of GPLv3 is what conflicts with [verified boot](36-verified-boot.md). For a consumer product, the user must be able to install a modified version of the GPLv3 program and run it on the device. A device that accepts only images signed by the manufacturer does not allow this. The usual answers are:

- Keep GPLv3 code out of the product with `INCOMPATIBLE_LICENSE`. This is the common choice.
- Provide a documented way to unlock the device, or to enroll the key of the user. Secrets must then be erased during the unlock.
- Ask a lawyer if the product is outside the "User Product" definition, as some industrial equipment is.

A GPLv3 program often arrives through a dependency. The most frequent cases are `bash`, `coreutils`, `readline`, and `gdbserver`. BusyBox, `toybox`, `libedit`, and `dropbear` cover most needs of a small device. `buildhistory` and the manifest of the previous release show when a new one enters the image.

Two habits limit the cost of compliance. Produce the manifests, texts, and source archive in the release job and store them with the binaries. And run the license policy in every CI build, so that a refused license blocks a merge request instead of a launch.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `LIC_FILES_CHKSUM` does not match after an upgrade | The text changed, sometimes only the years | Read the difference, then update the checksum and explain it |
| `Nothing PROVIDES` or `it has incompatible license(s)` | All the packages of the recipe are refused | Replace the component, or add an exception for one package |
| `is an invalid license wildcard entry` | Unsupported `*` in `INCOMPATIBLE_LICENSE` | Use one of the three supported wildcards, or full names |
| `Has a restricted license ... not listed in your LICENSE_FLAGS_ACCEPTED` | The recipe sets `LICENSE_FLAGS` | Check the terms, then accept the flag for this recipe |
| The source archive lacks a component | The recipe has a wrong `LICENSE`, or a filter excludes it | Fix the recipe, and compare with the manifest |

## Summary

- `LICENSE` uses SPDX identifiers with `&` and `|` in 6.0. `LIC_FILES_CHKSUM` detects a change of terms.
- `INCOMPATIBLE_LICENSE` applies to target packages. Exceptions name one package and one license.
- An image has two manifests. The one for the bootloader and the kernel is easy to forget.
- `archiver` exports the sources, but not your layers.
- GPLv3 and a locked device need a decision before the design, not before the launch.

The next chapter, [SBOM](33-sbom.md), delivers the same license data in a standard format.

## Review questions

1. A recipe has `LICENSE = "GPL-3.0-only | MIT"` and the distro refuses `GPL-3.0*`. Does the build accept its packages?
2. Why does `INCOMPATIBLE_LICENSE = "GPL-3.0*"` not block the cross-compiler?
3. What is the difference between `LICENSE_FLAGS` and `INCOMPATIBLE_LICENSE`?
4. Your release publishes `license.manifest` and `tmp/deploy/sources/`. Name two things that are still missing for the GPL.
5. Why does verified boot make GPLv3 code difficult in a consumer product?
