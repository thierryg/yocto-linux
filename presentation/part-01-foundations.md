# Part I: Foundations

From the choice of a build system to the first login prompt

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 1 | Embedded Linux build systems | |
| 2 | Architecture and ecosystem | |
| 3 | Host setup and first build | Lab 1 |
| 4 | Anatomy of a build directory | Lab 1 |

> **Trainer:** Ask each participant which build system and which release they use today. Start Step 4 of Lab 1 before the theory if the caches are not filled: the build can run during Chapters 1 and 2.

## What a release contains

| On the device | At the manufacturer |
|---|---|
| Boot firmware | Toolchain and SDK |
| Kernel, device trees, modules | Debug symbols |
| Root filesystem | License manifest and sources |
| Update client | SBOM and CVE report |

- **Consistent**: all of them come from the same build.
- **Repeatable**: last year's release plus one patch.
- **Traceable**: source and configuration of each binary.

## Anatomy of the system

![Parts on the device, and artifacts that stay with the manufacturer](../illustrations/i1.1-system-anatomy.svg)

## Four approaches, four units of work

| Tool | Unit | Strength |
|---|---|---|
| Yocto Project | Task of a recipe | Tracks every change, layers |
| Buildroot | Image | Simple, readable end to end |
| OpenWrt | Network device | Networking, router support |
| Debian-based | Prebuilt package | No compilation, huge archive |

> **Trainer:** Avoid a debate about the best tool. Ask what happens in each one when the build options of a library change: this question shows the real difference.

## Selection criteria

- **Product count**: the strongest argument for layers
- **Lifetime** against the support window
- **Team**: one owner, and one more person to cover absences
- **Binary packages** in the field, or complete images
- **Update strategy** and existing integration
- **SoC vendor**: what does it really validate?
- **Compliance**: what does the tool generate by itself?

## Decision tree

| Question, in order | Yes leads to |
|---|---|
| Router or access point supported by OpenWrt? | OpenWrt |
| Is Debian enough, for the whole product life? | Debian-based tool |
| Several products, boards, or variants? | Yocto Project |
| BSP only for Yocto? Feeds, SDK, caches? | Yocto Project |
| More products planned, and time to learn? | Yocto Project |
| None of these | Buildroot |

Figure D1.1 in the book shows the complete tree.

> **Trainer:** Let the group apply the tree to one of their own products. The result is a starting point: confirm it with a two-week trial.

## The real costs of Yocto

| Situation | Order of magnitude |
|---|---|
| First build, no cache | Hours |
| Clean directory, warm shared state | Minutes |
| Change in one application | Minutes or less |
| Change in the C library | Hours |

The largest cost comes later: point releases, CVE triage, rebases, and an LTS migration every two to four years.

## When not to use Yocto

- A prototype this week
- A server, or a PC in a box
- One simple product, and no second one planned
- A team that only writes containers
- Nobody will own the build system

> **Trainer:** The last point matters most. A tree without an owner freezes on an end-of-life release, whatever the tool.

## Who does what

| Name | What it is |
|---|---|
| BitBake | Task executor |
| OpenEmbedded | Community and metadata model |
| OE-Core | Core layer: toolchain, base recipes, classes |
| Yocto Project | Umbrella project: tests, releases, documentation |
| Poky | Reference distro, for tests |

Poky is not Yocto, and the `poky` repository stopped at 5.3.

## Project repositories

{{diagram D2.1}}

> **Trainer:** Many participants know only the combined poky repository. Show that its parts are now cloned separately, and that the Poky distro continues in meta-yocto.

## Four kinds of metadata

| Kind | Files | Scope |
|---|---|---|
| Recipe | `.bb`, `.bbappend` | One piece of software |
| Class | `.bbclass` | The recipes that inherit it |
| Configuration | `.conf` | The whole build |
| Layer | Directory with `layer.conf` | One owner, one subject |

## Three independent axes

```bitbake
# conf/machine/acme-gw.conf: hardware
SERIAL_CONSOLES = "115200;ttyS2"

# conf/distro/acme.conf: policy
INIT_MANAGER = "systemd"

# recipes-acme/images/acme-image.bb: content
IMAGE_INSTALL:append = " acme-agent"
```

Changes with the board? Machine. Same on all boards? Distro. Differs between images of one board? Image.

## The layer stack

![Layers from the core at the bottom to the product at the top](../illustrations/i2.1-layer-stack.svg)

> **Trainer:** The golden rule: never edit a layer that you do not own. Ask who has a modified vendor layer in production.

## Release calendar

{{diagram D2.2}}

> **Trainer:** Two LTS releases overlap for about two years. This is the migration window. Check the releases page of the project before the course, because dates move.

## Before you adopt a layer

| Check | How |
|---|---|
| Supports your release | Branch name, `LAYERSERIES_COMPAT` |
| Is maintained | Recent commits, named maintainer |
| Has no side effect | `yocto-check-layer` |
| Acceptable dependencies | `LAYERDEPENDS` |

## Host requirements

| Item | For 6.0 |
|---|---|
| Distribution | Tested list, or a container |
| Disk | 140 GB free for a build from source |
| RAM | 32 GB |
| Tools | Git 2.22, tar 1.28, Python 3.9, GCC 10.1 |
| Locale | `en_US.UTF-8` |
| User namespaces | Usable by a normal user |

Ubuntu 24.04 restricts user namespaces: add an AppArmor profile.

## `bitbake-setup`

```bash
git clone -b 2.18 https://git.openembedded.org/bitbake
./bitbake/bin/bitbake-setup list
./bitbake/bin/bitbake-setup init --non-interactive \
    oe-nodistro-wrynose nodistro machine/qemuarm64
```

- One JSON file gives the sources, the layers, and the fragments.
- `status` shows what changed, and `update` applies it.
- A branch moves. A tag or a commit does not.

## Setup tools

| Tool | Good when |
|---|---|
| `bitbake-setup` | New project on 5.3 or later |
| Manual clones | You learn, or debug the setup |
| `kas` | One YAML file for each variant, CI, container |
| `repo` | Your vendor delivers its BSP this way |
| Submodules | Few layers |

With any tool: pin every source, and keep the list in Git.

## Containers and `buildtools`

- Same **user ID** as the owner of the mounted directories
- Same **path** inside and outside: `tmp/` has absolute paths
- **Caches** outside the container
- **User namespaces** allowed by the security profile

`buildtools-extended` brings Git, Python, and a compiler to a host that you cannot change.

## From setup to login

{{diagram D3.1}}

## First image

```bash
. oe-nodistro-wrynose/build/init-build-env

bitbake-config-build enable-fragment \
    core/yocto/sstate-mirror-cdn
bitbake-config-build enable-fragment \
    core/yocto/root-login-with-empty-password

bitbake core-image-minimal
runqemu nographic slirp snapshot
```

Leave a blocked console with `Ctrl-A`, then `X`.

## Reading the console

```text
MACHINE              = "qemuarm64"
DISTRO               = "nodistro"
meta                 = "wrynose:85c7220a16f5..."
Sstate summary: Wanted 3195 Local 0 Mirrors 1548
  Missed 1647 Current 0 (48% match, 0% complete)
```

- Configuration first: machine, distro, layer revisions
- **Missed** tasks run. The line predicts the duration.
- On failure: first error, then the log file it names
- `-k` continues with the independent tasks

> **Trainer:** Run a build of an image that is already built, and let the participants explain each line. Then change one variable, and compare the summary line.

## Configuration files, in parse order

| File | Use it for |
|---|---|
| `site.conf` | Host: caches, proxies |
| `auto.conf` | Values generated by CI |
| `toolcfg.conf` | Fragments, written by the tool |
| `local.conf` | Personal, temporary |
| Machine, then distro | Product |

Nothing that the product needs stays in `local.conf`.

## Three directories to place

| Variable | Share it? | If you lose it |
|---|---|---|
| `DL_DIR` | Yes | Download again, if it still exists |
| `SSTATE_DIR` | Yes | Hours of build |
| `TMPDIR` | No, local disk only | Minutes |

The defaults put all three inside the build directory. Move the first two.

## Directories and variables

{{diagram D4.1}}

## Inside a work directory

| Path | Variable | Written by |
|---|---|---|
| `sources/` | `UNPACKDIR` | `do_unpack` |
| `sources/<name>-<version>/` | `S` | `do_patch` |
| `build/` or `S` | `B` | `do_compile` |
| `image/` | `D` | `do_install` |
| `packages-split/` | `PKGDEST` | `do_package` |
| `temp/` | `T` | Every task: logs and scripts |

> **Trainer:** When a task fails: read log.do_task, then run.do_task. Participants often search the console for a message that is in the log.

## The annotated tree

![Build tree with the variable of each folder, colored by what can be deleted](../illustrations/i4.1-build-tree.svg)

## What a deletion costs

| Delete | Cost |
|---|---|
| `tmp/` | Minutes, with shared state |
| `-c clean` | A restore |
| `-c cleansstate` | A real rebuild |
| `-c cleanall` | Download and rebuild. Avoid with a shared `DL_DIR` |
| `sstate-cache/` | Hours |
| `cache/` | PR and equivalence data |

> **Trainer:** Ask who runs cleansstate every day. It hides a missing dependency, which Part II teaches to find.

## Lab 1: First build and boot

- Prepare the host, and create a setup with `bitbake-setup`.
- Build `core-image-minimal` for `qemuarm64`, and boot it.
- Find the logs, the packages, and the size of the image.
- Delete `tmp/`, and measure the restore.

**Result:** login prompt in QEMU, and `verify.sh` passes.

> **Trainer:** Plan two hours with a filled cache. Without one, start the build the evening before. Keep the build directory: all other labs use it.

## Recap

- A release is more than an image: SDK, symbols, SBOM.
- Yocto pays off with several products and long lifetimes.
- Machine, distro, and image are independent decisions.
- Follow an LTS, and use the overlap to migrate.
- Pin every source. Share the caches. `tmp/` is disposable.
