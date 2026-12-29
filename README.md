# Yocto Project: Technical Reference and Training Course

An advanced course and reference book on the Yocto Project build system, for embedded Linux engineers. All sources are Markdown. A Python 3 script converts them to PDF.

```bash
cd tools && npm install && cd ..        # Mermaid CLI, once
python3 tools/md2pdf.py all             # Every PDF, in build/
```

Start with [About this book](book/00-front-matter.md), the [lab handbook](labs/README.md), or the [BitBake reference card](refcard/bitbake-refcard.md).

## Contents

1. [Scope](#1-scope)
2. [Yocto release baseline](#2-yocto-release-baseline)
3. [Repository layout](#3-repository-layout)
4. [Course map](#4-course-map)
5. [Detailed outline](#5-detailed-outline)
6. [Labs](#6-labs)
7. [Training tracks](#7-training-tracks)
8. [Diagrams and illustrations](#8-diagrams-and-illustrations)
9. [Markdown to PDF conversion](#9-markdown-to-pdf-conversion)
10. [Writing conventions](#10-writing-conventions)
11. [Source documents](#11-source-documents)
12. [Project choices](#12-project-choices)
13. [References](#13-references)

## 1. Scope

### Audience

Embedded Linux system engineers who maintain or are about to own a Yocto-based product.

### Prerequisites

- Linux command line, shell scripting, and Git
- Cross-compilation basics, Make, and CMake or Meson
- Working knowledge of a bootloader, the kernel configuration, and the device tree
- Enough Python to read a class or a test case

### Learning outcomes

After the course, an engineer can:

- Explain how BitBake turns metadata into a task graph, and predict what a change will rebuild.
- Write, debug, and upstream recipes, classes, and append files.
- Structure layers so that the distro, machine, and image policies stay independent.
- Bring up a board: boot firmware, U-Boot, kernel, device tree, and storage layout.
- Give application developers a usable SDK and debug workflow.
- Run reproducible, cached, and tested builds in CI.
- Ship a secured product: SBOM, CVE triage, license compliance, verified boot, and OTA updates.
- Plan an LTS strategy and migrate a product between releases.

### Deliverables

| Deliverable | Source | Purpose |
|---|---|---|
| Reference book | `book/` | Full technical text, read alone or used as a reference |
| Slide decks | `presentation/` | One deck per part, a condensed view of the book for the trainer |
| Labs | `labs/` | Step-by-step exercises with solutions and a teaching layer |
| Reference card | `refcard/` | BitBake on two A4 pages |
| PDF output | `build/` | Generated; only the [reference book](build/yocto-reference-book.pdf) is committed |

### Out of scope

General Linux kernel driver development, C/C++ programming, and electronics.

## 2. Yocto release baseline

Release status as of December 2026:

| Release | Codename | Status | Use in this course |
|---|---|---|---|
| 5.0 | Scarthgap | LTS until April 2028 | "Legacy LTS" notes, migration starting point |
| 6.0 | Wrynose | LTS until April 2030 | Baseline for all text, examples, and labs |
| 6.1 | Blacksail | Stable until April 2027 | "Next release" notes |
| 6.2 | Garburn | In development | Not covered |

Kirkstone (4.0) is end-of-life. It appears only in the migration chapter.

Many published books and tutorials predate the changes below. Each one gets explicit coverage:

| Change | Since | Chapter |
|---|---|---|
| The `poky` repository `master` branch is no longer updated; `bitbake-setup` or separate clones replace it | 5.3 | 3 |
| `S = "${WORKDIR}/..."` is an error; use `UNPACKDIR` | 5.3 | 10, 11 |
| `kernel-fitimage` class removed; use `kernel-fit-image` and a separate FIT recipe | 5.3 | 24 |
| `INIT_MANAGER` defaults to `systemd` for `nodistro` (Poky still defaults to SysVinit) | 6.0 | 26 |
| `*_FEATURES_BACKFILL*` replaced by `*_FEATURES_DEFAULTS` and `*_FEATURES_OPTED_OUT` | 6.0 | 18, 19 |
| `wic` lives in its own repository; layer kickstart files move to `files/wic/` | 6.0 | 21 |
| `npm` and `npmsw` fetchers disabled in 6.0, then re-enabled in 6.1 | 6.0, 6.1 | 8, 16 |
| `cve-check` removed; `sbom-cve-check` and `vex` classes are used for CVE analysis | 6.0 | 34 |
| SPDX 2.2 output removed; SPDX 3.0 through `create-spdx` | 6.0 | 33 |
| `LICENSE` uses SPDX expressions (`AND`, `OR`); the older syntax is converted with a warning | 6.1 | 32 |

## 3. Repository layout

```text
.
├── README.md                  # This file: master outline
├── .gitignore                 # Excludes book/other/ and generated files
├── book/
│   ├── 00-front-matter.md
│   ├── part-01-foundations/
│   │   ├── 00-introduction.md
│   │   ├── 01-build-systems-landscape.md
│   │   └── ...
│   ├── ...
│   ├── part-10-capstone/
│   ├── appendices/
│   └── other/                 # Local source documents, ignored by Git
├── presentation/              # One Markdown deck per part
├── refcard/                   # BitBake reference card
├── illustrations/             # Hand-authored vector drawings (*.svg)
├── labs/
│   ├── lab-01-first-build/    # Instructions, starter files, solution
│   ├── ...
│   └── meta-training/         # Teaching layer shared by all labs
├── tools/
│   ├── md2pdf.py              # Markdown to PDF converter
│   ├── package.json           # Mermaid CLI
│   ├── requirements.txt       # WeasyPrint
│   └── style/                 # Style sheets and Mermaid theme
└── build/                     # Generated PDFs and rendered diagrams; only yocto-reference-book.pdf is committed
```

## 4. Course map

```mermaid
flowchart TD
    P1["Part I: Foundations"] --> P2["Part II: BitBake internals"]
    P2 --> P3["Part III: Recipes and packaging"]
    P3 --> P4["Part IV: Layers, distro, machine, image"]
    P4 --> P5["Part V: BSP and boot"]
    P4 --> P6["Part VI: Application development"]
    P4 --> P7["Part VII: Quality, test, and CI"]
    P5 --> P8["Part VIII: Security and compliance"]
    P7 --> P8
    P6 --> P9["Part IX: Production and maintenance"]
    P8 --> P9
    P9 --> P10["Part X: Capstone project"]
```

## 5. Detailed outline

Each chapter has the same structure: objectives, theory, annotated examples, diagrams, common failures and how to diagnose them, a summary, and review questions. Diagram IDs use the form `D<chapter>.<n>` and illustration IDs use `I<chapter>.<n>`.

### Part I: Foundations

#### Chapter 1. Embedded Linux build systems

- 1.1 What a build system must produce: toolchain, boot firmware, kernel, root filesystem, SDK, and compliance artifacts
- 1.2 Comparison of Yocto, Buildroot, OpenWrt, and Debian-based approaches
- 1.3 Selection criteria: product count, lifetime, team size, binary packages, and update strategy
- 1.4 The real costs of Yocto: learning curve, disk, build time, and maintenance
- 1.5 When not to use Yocto
- **Diagrams:** D1.1 flowchart, build system decision tree
- **Illustrations:** I1.1 anatomy of an embedded Linux system

#### Chapter 2. Yocto Project architecture and ecosystem

- 2.1 Yocto Project, OpenEmbedded, OE-Core, BitBake, and Poky: who does what
- 2.2 The metadata model: recipes, classes, configuration, and layers
- 2.3 Governance, contribution flow, and the Autobuilder
- 2.4 Release cadence, codenames, point releases, and LTS policy
- 2.5 Layer ecosystem: Layer Index, `meta-openembedded`, vendor BSP layers, and the Yocto Project Compatible program
- **Diagrams:** D2.1 component diagram, project repositories; D2.2 timeline, release and LTS calendar
- **Illustrations:** I2.1 the layer stack

#### Chapter 3. Host setup and first build

- 3.1 Host requirements: supported distributions, disk, RAM, locale, and user namespaces
- 3.2 Setup with `bitbake-setup`: configurations, sources, and `init`, `status`, and `update`
- 3.3 Alternatives: manual clones, `kas`, `repo`, and Git submodules
- 3.4 Containerized build hosts, and why `buildtools-extended` exists
- 3.5 First image for `qemuarm64`, then boot with `runqemu`
- 3.6 Reading the BitBake console output
- **Diagrams:** D3.1 sequence, from `bitbake-setup init` to a booted QEMU target
- **Lab:** 1

#### Chapter 4. Anatomy of a build directory

- 4.1 `conf/`: `local.conf`, `bblayers.conf`, `site.conf`, and `auto.conf`
- 4.2 `DL_DIR`, `SSTATE_DIR`, and `TMPDIR`
- 4.3 `tmp/work/`: `WORKDIR`, `UNPACKDIR`, `S`, `B`, `D`, `PKGD`, and `temp/`
- 4.4 `tmp/deploy/`, `tmp/pkgdata/`, `tmp/stamps/`, and `tmp/log/`
- 4.5 What is safe to delete, and what each deletion costs
- **Diagrams:** D4.1 object, directories and the variables that point to them
- **Illustrations:** I4.1 annotated build tree
- **Lab:** 1

### Part II: BitBake internals

#### Chapter 5. Metadata language

- 5.1 File types: `.bb`, `.bbappend`, `.bbclass`, `.conf`, and `.inc`
- 5.2 Assignment operators: `=`, `:=`, `?=`, `??=`, `+=`, `=+`, `.=`, and `=.`
- 5.3 Override syntax: `:append`, `:prepend`, `:remove`, and conditional overrides
- 5.4 Variable flags and inline Python `${@...}`
- 5.5 Shell functions, Python functions, and anonymous Python
- 5.6 `inherit`, `inherit_defer`, `INHERIT`, `include`, `require`, and `include_all`
- 5.7 `addtask`, `deltask`, `EXPORT_FUNCTIONS`, and event handlers
- **Diagrams:** D5.1 flowchart, operator evaluation order
- **Lab:** 2

#### Chapter 6. Parsing and the datastore

- 6.1 Parse order: `bblayers.conf`, `layer.conf`, `bitbake.conf`, then recipes and appends
- 6.2 `DataSmart`: copy-on-write storage, lazy expansion, and flags
- 6.3 `OVERRIDES` resolution, step by step
- 6.4 Parse cache, and what invalidates it
- 6.5 `BBCLASSEXTEND` and recipe variants
- 6.6 Inspection with `bitbake-getvar` and `bitbake -e`
- **Diagrams:** D6.1 class, datastore classes; D6.2 sequence, parsing one recipe; D6.3 object, datastore state before and after overrides
- **Lab:** 2

#### Chapter 7. Execution engine

- 7.1 Client, server, cooker, and worker processes
- 7.2 Provider selection: `PROVIDES`, `PREFERRED_PROVIDER`, `PREFERRED_VERSION`, and `DEFAULT_PREFERENCE`
- 7.3 Dependency types: `DEPENDS`, `RDEPENDS`, `[depends]`, `[rdepends]`, `[deptask]`, `[rdeptask]`, and `[recrdeptask]`
- 7.4 Run queue construction, schedulers, and `BB_NUMBER_THREADS`
- 7.5 Task environment: filtered variables, network isolation, `fakeroot`, and `pseudo`
- 7.6 Pressure-based throttling: `BB_PRESSURE_MAX_CPU`, `BB_PRESSURE_MAX_IO`, and `BB_PRESSURE_MAX_MEMORY`
- 7.7 Reading graphs from `bitbake -g` and `taskexp`
- **Diagrams:** D7.1 class, cooker, task data, and run queue; D7.2 sequence, life of a `bitbake <target>` command; D7.3 state, task life cycle
- **Lab:** 3

#### Chapter 8. Fetchers and source management

- 8.1 `SRC_URI` syntax, parameters, and checksums
- 8.2 Fetch order: `PREMIRRORS`, upstream, then `MIRRORS`
- 8.3 Git details: `SRCREV`, `AUTOREV`, `tag=`, shallow clones, LFS, and submodules
- 8.4 Private sources: SSH, tokens, and `netrc` without leaking credentials
- 8.5 Offline builds: `BB_NO_NETWORK`, `BB_FETCH_PREMIRRORONLY`, and source mirrors
- 8.6 `externalsrc`, and its effect on reproducibility
- **Diagrams:** D8.1 class, fetcher hierarchy; D8.2 sequence, fetch with mirror fallback

#### Chapter 9. Signatures, shared state, and hash equivalence

- 9.1 Base hash, task hash, and unified hash
- 9.2 What enters a signature, and how to exclude variables correctly
- 9.3 Shared state objects, setscene tasks, and relocation
- 9.4 Hash equivalence: `BB_HASHSERVE`, output hashes, and early cutoff
- 9.5 `uninative` and sharing native artifacts across host distributions
- 9.6 Sharing sstate through NFS, HTTP mirrors, and CDNs
- 9.7 Diagnosis of unexpected rebuilds with `bitbake-diffsigs`, `bitbake-dumpsig`, and `-S printdiff`
- 9.8 Cache pruning and sizing
- **Diagrams:** D9.1 class, signature generators; D9.2 sequence, setscene lookup with a hash equivalence server; D9.3 flowchart, "why did this rebuild?"
- **Illustrations:** I9.1 a rebuild wave stopped by hash equivalence
- **Lab:** 4

### Part III: Recipes and packaging

#### Chapter 10. Recipe anatomy

- 10.1 Naming and versioning: `PN`, `PV`, `PR`, `PE`, and Git-based versions
- 10.2 Mandatory metadata: `SUMMARY`, `LICENSE`, `LIC_FILES_CHKSUM`, and `SRC_URI`
- 10.3 `S`, `B`, and `UNPACKDIR` after the `WORKDIR` change
- 10.4 Local files and the `FILESPATH` search order
- 10.5 Build and runtime dependencies
- 10.6 `PACKAGECONFIG`: designing optional features
- 10.7 Recipe style guide and `bitbake-layers create-layer` templates
- **Diagrams:** D10.1 object, one recipe and its resolved variables
- **Lab:** 5

#### Chapter 11. Task pipeline

- 11.1 `do_fetch`, `do_unpack`, and `do_patch`
- 11.2 `do_prepare_recipe_sysroot`, `do_configure`, and `do_compile`
- 11.3 `do_install` and `do_populate_sysroot`
- 11.4 `do_package`, `do_packagedata`, `do_package_qa`, and `do_package_write_*`
- 11.5 `do_populate_lic`, `do_deploy`, and SPDX tasks
- 11.6 Adding a custom task without breaking caching: `[cleandirs]`, `[dirs]`, `[vardeps]`, and `[nostamp]`
- **Diagrams:** D11.1 flowchart, default task graph with inter-recipe dependencies; D11.2 sequence, data flow from source to package
- **Lab:** 5

#### Chapter 12. Classes and build system integration

- 12.1 `base`, `autotools`, `cmake`, `meson`, `pkgconfig`, and `kernel-module-split`
- 12.2 `systemd`, `useradd`, `update-alternatives`, and `update-rc.d`
- 12.3 `allarch`, `nopackages`, `deploy`, and `bin_package`
- 12.4 Prebuilt vendor binaries: stripping, sonames, and QA exceptions
- 12.5 Writing a class: `classes/`, `classes-recipe/`, and `classes-global/`
- **Diagrams:** D12.1 class, inheritance of common classes
- **Lab:** 6

#### Chapter 13. Packaging

- 13.1 `PACKAGES`, `FILES`, and splitting order
- 13.2 Automatic runtime dependencies: shared libraries and `pkg-config`
- 13.3 `RDEPENDS`, `RRECOMMENDS`, `RCONFLICTS`, `RPROVIDES`, and `RREPLACES`
- 13.4 Package scripts, first-boot execution, and read-only root filesystems
- 13.5 Dynamic packages with `do_split_packages`
- 13.6 RPM, IPK, and DEB back ends
- 13.7 Package feeds: `PACKAGE_FEED_URIS`, server setup, signing, and the limits of upgrades in the field
- 13.8 Queries with `oe-pkgdata-util`
- **Diagrams:** D13.1 flowchart, package splitting; D13.2 object, one recipe and its output packages
- **Lab:** 6

#### Chapter 14. Sysroots and toolchains

- 14.1 Build, host, and target triplets in OpenEmbedded
- 14.2 Recipe-specific sysroots and `SYSROOT_DIRS`
- 14.3 `native`, `cross`, `cross-canadian`, and `nativesdk`
- 14.4 Toolchain bootstrap: binutils, GCC, and the C library
- 14.5 Choosing the C library (glibc or musl) and the compiler (GCC or Clang)
- 14.6 `TUNE_FEATURES`, `DEFAULTTUNE`, and package architectures
- 14.7 Multilib
- **Diagrams:** D14.1 flowchart, toolchain bootstrap order; D14.2 object, sysroot content of one recipe

#### Chapter 15. Patches and devtool

- 15.1 `devtool add`, `modify`, `update-recipe`, `finish`, and `reset`
- 15.2 `devtool upgrade` and `devtool check-upgrade-status`
- 15.3 `recipetool create` and `recipetool appendsrcfile`
- 15.4 Patch hygiene: `Upstream-Status`, sign-off, and CVE tags
- 15.5 Patch conflicts and fuzz, and where Quilt still helps
- 15.6 `.bbappend` best practices, and when a fork is better
- **Diagrams:** D15.1 sequence, `devtool modify` to `devtool finish`; D15.2 state, workspace life cycle
- **Lab:** 7

#### Chapter 16. Language ecosystems

- 16.1 Python: `setuptools3`, `python_pep517`, and related back ends
- 16.2 Rust: `cargo`, crate fetching, and `cargo-update-recipe-crates`
- 16.3 Go: `go-mod` and offline module fetching
- 16.4 Node.js: vendoring options on 6.0, where the npm fetchers are disabled, and their return in 6.1
- 16.5 Effects on reproducibility, licensing, and SBOM quality
- **Diagrams:** D16.1 flowchart, offline dependency resolution by language

### Part IV: Layers, distro, machine, and image

#### Chapter 17. Layer design

- 17.1 `layer.conf`: `BBFILE_COLLECTIONS`, `BBFILE_PRIORITY`, `LAYERDEPENDS`, and `LAYERSERIES_COMPAT`
- 17.2 Separation of BSP, distro, and application layers
- 17.3 `BBMASK`, `BBFILES_DYNAMIC`, and dynamic layers
- 17.4 Validation with `yocto-check-layer`
- 17.5 Multi-product repository strategies and revision pinning
- **Diagrams:** D17.1 component, product layer architecture; D17.2 flowchart, append and priority resolution
- **Lab:** 8

#### Chapter 18. Distro configuration

- 18.1 Role of a distro, and why Poky is a reference and not a product base
- 18.2 `DISTRO_FEATURES`, `DISTRO_FEATURES_DEFAULTS`, and `DISTRO_FEATURES_OPTED_OUT`
- 18.3 `INIT_MANAGER`, C library, and package format
- 18.4 Version pinning and preferred providers
- 18.5 Shipping a distro with `bitbake-setup` configurations
- **Diagrams:** D18.1 object, effective feature set after defaults and opt-outs
- **Lab:** 8

#### Chapter 19. Machine configuration

- 19.1 Structure of a machine `.conf` file
- 19.2 `MACHINE_FEATURES`, `COMBINED_FEATURES`, and `MACHINEOVERRIDES`
- 19.3 `MACHINE_ESSENTIAL_EXTRA_RDEPENDS` and related variables
- 19.4 SoC families and shared include files
- 19.5 Assessing the quality of a vendor BSP
- **Diagrams:** D19.1 class, machine, SoC, and tune include hierarchy
- **Lab:** 11

#### Chapter 20. Images and root filesystems

- 20.1 `image.bbclass`, `core-image`, and `IMAGE_INSTALL`
- 20.2 `IMAGE_FEATURES`, package groups, and `extrausers`
- 20.3 Separate development and production images
- 20.4 Root filesystem construction: package manager, post-install scripts, and post-process commands
- 20.5 `IMAGE_FSTYPES`: ext4, SquashFS, EROFS, UBI, and archives
- 20.6 Custom image types and conversions: `IMAGE_CMD`, `CONVERSIONTYPES`, and `CONVERSION_CMD`
- 20.7 Initramfs images and bundling with the kernel
- 20.8 Read-only root filesystem and state management with overlays
- 20.9 Root filesystem size control
- **Diagrams:** D20.1 sequence, `do_rootfs` to `do_image_complete`; D20.2 class, root filesystem and package manager classes
- **Lab:** 9

#### Chapter 21. Storage layout with WIC

- 21.1 Kickstart (`.wks`) syntax and variables in `.wks.in` files
- 21.2 Source plugins: `rootfs`, `bootimg_partition`, `bootimg_efi`, and `rawcopy`
- 21.3 `files/wic/` for kickstart files, `scripts/lib/wic/plugins/source/` for plugins, and the split of `wic` from OE-Core
- 21.4 A/B partitioning, data partitions, and alignment for eMMC
- 21.5 Block maps and fast flashing with `bmaptool`
- 21.6 Writing a source plugin
- **Diagrams:** D21.1 class, WIC plugin model
- **Illustrations:** I21.1 eMMC layout with A/B slots
- **Lab:** 9

#### Chapter 22. Configuration at scale

- 22.1 Built-in and custom configuration fragments, and `bitbake-config-build`
- 22.2 Multiconfig builds and `mcdepends`
- 22.3 Heterogeneous SoCs: Linux on application cores with an RTOS on a microcontroller core
- 22.4 Product variants without copy and paste
- **Diagrams:** D22.1 component, multiconfig build of a heterogeneous SoC

### Part V: BSP and boot

#### Chapter 23. Boot chain

- 23.1 ROM code, SPL, TF-A, OP-TEE, and U-Boot on Arm; UEFI on x86
- 23.2 U-Boot recipes: `UBOOT_CONFIG` flags, `UBOOT_CONFIG_FRAGMENTS`, and environment handling
- 23.3 Packaging firmware and SoC-specific boot images
- 23.4 Boot flow standards: extlinux, boot scripts, and standard boot
- **Diagrams:** D23.1 sequence, power-on to user space; D23.2 component, boot firmware artifacts
- **Illustrations:** I23.1 boot media offsets
- **Lab:** 11

#### Chapter 24. Linux kernel

- 24.1 `linux-yocto` compared with a custom kernel recipe
- 24.2 `kernel.bbclass`, `kernel-yocto`, and `KBUILD_DEFCONFIG`
- 24.3 Configuration fragments, `.scc` files, and `do_kernel_configcheck`
- 24.4 Out-of-tree modules, module packaging, and autoloading
- 24.5 FIT images with `kernel-fit-image`
- 24.6 Rust support in the kernel
- 24.7 Choosing a kernel version: vendor, stable, or LTS, and the maintenance cost of each
- **Diagrams:** D24.1 flowchart, kernel configuration assembly; D24.2 object, content of a FIT image
- **Lab:** 10

#### Chapter 25. Device tree and board bring-up

- 25.1 `KERNEL_DEVICETREE`, external device trees, and `devicetree.bbclass`
- 25.2 Overlays, and who applies them
- 25.3 Bring-up checklist, from UART to network boot
- 25.4 Fast iteration over TFTP and NFS
- 25.5 Creating a BSP layer for a custom board
- **Diagrams:** D25.1 state, board bring-up stages
- **Lab:** 11

#### Chapter 26. Init system and system integration

- 26.1 systemd, SysVinit, and BusyBox init: selection and consequences
- 26.2 Services, sockets, watchdogs, and presets in recipes
- 26.3 udev rules, networking, and time synchronization
- 26.4 Users, groups, file ownership, and static IDs
- 26.5 Factory data and first-boot provisioning
- **Diagrams:** D26.1 sequence, systemd startup of a product application

### Part VI: Application development

#### Chapter 27. SDK and extensible SDK

- 27.1 Standard SDK: `populate_sdk`, content, and customization
- 27.2 Extensible SDK, and running SDK workflows directly from a build
- 27.3 `TOOLCHAIN_TARGET_TASK`, `TOOLCHAIN_HOST_TASK`, and CMake or Meson integration
- 27.4 SDK distribution, versioning, and compatibility with target images
- **Diagrams:** D27.1 flowchart, choosing between SDK workflows; D27.2 component, SDK content
- **Lab:** 12

#### Chapter 28. Debugging and profiling

- 28.1 Debug packages, `-dbg` splitting, and `debuginfod`
- 28.2 Remote debugging with `gdbserver`
- 28.3 `devtool ide-sdk` with VS Code
- 28.4 `perf`, `ftrace`, LTTng, eBPF tools, and `strace`
- 28.5 Core dumps from field devices
- 28.6 Debugging the build itself: logs, `devshell`, and `pydevshell`
- **Diagrams:** D28.1 sequence, remote debug session
- **Lab:** 12

### Part VII: Quality, test, and CI

#### Chapter 29. Build quality

- 29.1 `insane.bbclass`: `ERROR_QA`, `WARN_QA`, and `INSANE_SKIP` discipline
- 29.2 `buildhistory` and output comparison between builds
- 29.3 Reproducible builds: `SOURCE_DATE_EPOCH`, path remapping, and `diffoscope`
- 29.4 `buildstats` analysis
- **Diagrams:** D29.1 flowchart, triage of a QA failure

#### Chapter 30. Automated testing

- 30.1 `ptest`: writing, packaging, and running
- 30.2 `testimage` on QEMU and on hardware
- 30.3 The OEQA framework: test cases, targets, and dependencies
- 30.4 `testsdk` and `oe-selftest`
- 30.5 Hardware-in-the-loop with labgrid or LAVA
- **Diagrams:** D30.1 class, OEQA targets and test cases; D30.2 sequence, `testimage` run on QEMU
- **Lab:** 13

#### Chapter 31. Continuous integration

- 31.1 Pipeline stages: parse check, build, test, sign, and publish
- 31.2 Shared caches: writers, readers, and trust boundaries
- 31.3 Runner sizing, ephemeral runners, and storage
- 31.4 Pinned manifests, release branches, and rebuilding a past release
- 31.5 Example pipelines for GitLab CI and GitHub Actions with self-hosted runners
- **Diagrams:** D31.1 component, CI infrastructure with sstate and hash servers; D31.2 sequence, merge request pipeline
- **Lab:** 14

### Part VIII: Security and compliance

#### Chapter 32. License compliance

- 32.1 `LICENSE` syntax, `LIC_FILES_CHKSUM`, and SPDX expressions
- 32.2 `INCOMPATIBLE_LICENSE` and its exceptions, and `LICENSE_FLAGS`
- 32.3 License manifests and deploying license texts
- 32.4 Source delivery with `archiver`
- 32.5 Copyleft obligations in practice, including GPLv3 on locked devices
- **Diagrams:** D32.1 flowchart, license decision for a new component

#### Chapter 33. SBOM

- 33.1 Why an SBOM, and what regulators and customers ask for
- 33.2 `create-spdx` and the SPDX 3.0 model
- 33.3 Tuning content: kernel configuration, `PACKAGECONFIG`, and package URLs
- 33.4 Recipe, package, and image documents
- 33.5 Validation, storage, and delivery with each release
- **Diagrams:** D33.1 class, SPDX 3.0 elements used by OpenEmbedded; D33.2 object, SBOM extract for one package
- **Lab:** 15

#### Chapter 34. Vulnerability management

- 34.1 CVE, CVSS, CPE, and VEX
- 34.2 `sbom-cve-check` (enabled with a configuration fragment) and `sbom-cve-check-recipe`
- 34.3 `CVE_PRODUCT`, `CVE_STATUS`, and the `vex` class
- 34.4 Triage process, backports, and kernel CVE volume
- 34.5 Point release tracking compared with cherry-picks
- 34.6 EU Cyber Resilience Act: effect on a Yocto-based product
- **Diagrams:** D34.1 sequence, from CVE publication to fielded fix; D34.2 state, life cycle of a CVE in a product
- **Lab:** 15

#### Chapter 35. System hardening

- 35.1 Compiler and linker flags with `security_flags.inc`
- 35.2 Removing development features from production images
- 35.3 Credentials, SSH host keys, and serial console access
- 35.4 Service sandboxing with systemd
- 35.5 Mandatory access control: SELinux and AppArmor through `meta-selinux` and `meta-security`
- 35.6 Kernel hardening options and module signing
- **Diagrams:** D35.1 component, attack surface of an embedded device

#### Chapter 36. Verified boot and data protection

- 36.1 Chain of trust from ROM fuses to the root filesystem
- 36.2 Signed U-Boot and FIT images; UEFI Secure Boot
- 36.3 `dm-verity` for the root filesystem
- 36.4 Storage encryption with TPM or OP-TEE key sealing
- 36.5 Key management: HSMs, development keys, production keys, and rotation
- **Diagrams:** D36.1 sequence, verified boot; D36.2 state, device security life cycle
- **Illustrations:** I36.1 chain of trust
- **Lab:** 16

#### Chapter 37. OTA updates

- 37.1 Update models: A/B images, delta updates, file trees, containers, and packages
- 37.2 RAUC, SWUpdate, Mender, and OSTree: comparison criteria
- 37.3 Integration: bundles, signatures, bootloader handshake, and rollback
- 37.4 Updating boot firmware safely
- 37.5 Data migration and fleet rollout
- **Diagrams:** D37.1 sequence, A/B update with rollback; D37.2 state, slot status
- **Lab:** 17

### Part IX: Production and maintenance

#### Chapter 38. Build and target performance

- 38.1 Measuring first: `buildstats` and `pybootchartgui`
- 38.2 Build tuning: parallelism, memory pressure, storage, and cache hit rate
- 38.3 Boot time reduction: firmware, kernel, and user space
- 38.4 Footprint reduction: kernel, libraries, and `PACKAGECONFIG`
- 38.5 Real-time kernels: selection and validation
- **Diagrams:** D38.1 flowchart, boot time optimization method
- **Illustrations:** I38.1 boot timeline before and after optimization

#### Chapter 39. Long-term maintenance and migration

- 39.1 Update policy: point releases, LTS changes, and support windows
- 39.2 Tracking upstream and reducing local changes
- 39.3 Migration method: inventory, warnings, layer order, and validation
- 39.4 Case study: Scarthgap 5.0 to Wrynose 6.0
- 39.5 Preview of the changes in Blacksail 6.1
- 39.6 Contributing upstream: mailing lists, `b4`, and review
- **Diagrams:** D39.1 flowchart, migration process; D39.2 timeline, product life against LTS windows
- **Lab:** 18

#### Chapter 40. Containers and virtualization

- 40.1 `meta-virtualization`: container engines and runtimes on the target
- 40.2 Building OCI images with OpenEmbedded
- 40.3 Host image and application container split
- 40.4 Effects on SBOM, updates, and footprint
- **Diagrams:** D40.1 component, container-based product architecture

### Part X: Capstone project

#### Chapter 41. Industrial gateway, end to end

- 41.1 Requirements and architecture
- 41.2 Layers, distro, and machine for the product
- 41.3 Custom application, service, and SDK
- 41.4 A/B storage layout, signed updates, and rollback
- 41.5 CI pipeline, automated tests, SBOM, and CVE report
- 41.6 Release checklist and design review
- **Diagrams:** D41.1 component, product architecture; D41.2 sequence, release process
- **Lab:** 19

### Appendices

- **A.** BitBake and OpenEmbedded command cheat sheet
- **B.** Variable reference, grouped by topic
- **C.** Task reference
- **D.** Troubleshooting guide: symptom, cause, diagnosis, and fix
- **E.** Release history and migration matrix
- **F.** Review checklists: recipe, layer, BSP, and production release
- **G.** Answers to review questions
- **H.** Glossary
- **I.** Annotated bibliography

## 6. Labs

All labs run on `qemuarm64` unless marked **HW**. Labs marked **HW** need a physical board, but their build steps still work without one.

| Lab | Title | Chapters | Verifiable result |
|---|---|---|---|
| 1 | First build and boot | 3, 4 | Login prompt in QEMU |
| 2 | Predict the value | 5, 6 | Predictions confirmed with `bitbake-getvar` |
| 3 | Explore the task graph | 7 | Critical path of an image identified |
| 4 | Find an unexpected rebuild | 9 | Faulty variable found with `bitbake-diffsigs` |
| 5 | Write a recipe from scratch | 10, 11 | Package installed and running on target |
| 6 | Write a reusable class | 12, 13 | Two recipes share the class |
| 7 | Patch with devtool | 15 | Clean patch in the layer, with `Upstream-Status` |
| 8 | Create a product layer and distro | 17, 18 | `yocto-check-layer` passes |
| 9 | Build an A/B disk image | 20, 21 | Partition table matches the specification |
| 10 | Kernel fragment and external module | 24 | Module autoloads at boot |
| 11 | BSP layer for a board (**HW**) | 19, 23, 25 | Board boots the custom machine |
| 12 | SDK and remote debugging | 27, 28 | Breakpoint hit on target |
| 13 | Automated image test | 30 | Custom OEQA test passes in `testimage` |
| 14 | CI pipeline with shared cache | 31 | Second run restores tasks from sstate |
| 15 | SBOM and CVE triage | 33, 34 | Report with justified `CVE_STATUS` entries |
| 16 | Signed FIT image and `dm-verity` | 36 | Modified image is rejected |
| 17 | A/B update with rollback | 37 | Failed update returns to the previous slot |
| 18 | Migrate a layer from 5.0 to 6.0 | 39 | Layer builds without deprecation warnings |
| 19 | Capstone: industrial gateway | 41 | Release checklist complete |

Each lab folder holds the instructions, starter files, a solution, and a verification script.

## 7. Training tracks

| Track | Duration | Chapters | Labs |
|---|---|---|---|
| Core | 5 days | 1–15, 17–21, 24 | 1–10 |
| BSP and boot | 2 days | 19, 21, 23–26 | 11 |
| Application development and CI | 2 days | 27–31 | 12–14 |
| Security and production | 3 days | 32–39 | 15–18 |
| Capstone | 2 days | 40–41 | 19 |

Chapters 16 and 22 are self-study reading for the Core track.

### Core track, day by day

| Day | Theme | Chapters | Labs |
|---|---|---|---|
| 1 | Architecture, setup, and metadata language | 1–6 | 1, 2 |
| 2 | Execution engine and caching | 7–9 | 3, 4 |
| 3 | Recipes, classes, and packaging | 10–13 | 5, 6 |
| 4 | Toolchains, devtool, layers, and distro | 14, 15, 17, 18 | 7, 8 |
| 5 | Machine, image, storage, and kernel | 19–21, 24 | 9, 10 |

Before day 1, participants pre-populate `DL_DIR` and `SSTATE_DIR` from a mirror. Otherwise, the first build uses most of the first day.

## 8. Diagrams and illustrations

| Type | Used for | Format |
|---|---|---|
| Class | BitBake, OEQA, and WIC code structure | Mermaid `classDiagram` |
| Object | Runtime state: datastore, recipe, FIT image, and SBOM | Mermaid `classDiagram` that shows named instances |
| Sequence | Build, fetch, boot, update, and debug flows | Mermaid `sequenceDiagram` |
| State | Task, workspace, CVE, and slot life cycles | Mermaid `stateDiagram-v2` |
| Component and flowchart | Architecture and decisions | Mermaid `flowchart` |
| Timeline | Releases and support windows | Mermaid `timeline` or `gantt` |
| Illustration | Layer stack, storage layout, and chain of trust | Hand-authored SVG |

Mermaid diagrams are written in the chapters, so that GitHub and GitLab display them. A line `*Figure D9.2. Title.*` under the block names the figure. The slides reuse a diagram of the book with a line `{{diagram D9.2}}`, so each diagram has one source.

Mermaid has no dedicated object diagram type, so instances are drawn as classes named `instance : Type`.

Sample of the sequence diagram style (simplified D9.2):

```mermaid
sequenceDiagram
    participant C as Cooker
    participant R as RunQueue
    participant H as Hash equivalence server
    participant S as Shared state cache
    participant W as Worker
    C->>R: Build the task graph
    R->>H: Query the unified hash for a task hash
    H-->>R: Unified hash
    R->>S: Check for a matching object
    alt Object found
        R->>W: Run the setscene task
        W->>S: Restore the output
    else Object missing
        R->>W: Run the real task
        W->>S: Store the output
        W->>H: Report the output hash
    end
```

## 9. Markdown to PDF conversion

`tools/md2pdf.py` is a Python 3 command-line tool that uses only the standard library. It calls Pandoc, Mermaid CLI, and WeasyPrint.

### Pipeline

1. Collect the Markdown files in outline order.
2. Check internal links, diagram IDs, and image paths. Stop with an error if one is broken.
3. Render Mermaid blocks with `mmdc` (Mermaid CLI) and cache the results by content hash.
4. Convert the Markdown to HTML with Pandoc: table of contents, numbering, and syntax highlighting.
5. Produce the PDF with WeasyPrint and the style sheets in `tools/style/`.

Mermaid can emit SVG labels as `foreignObject` elements, which WeasyPrint does not render. The script therefore exports diagrams as high-resolution PNG images for the PDF.

### Commands

```bash
python3 tools/md2pdf.py book                     # Full book
python3 tools/md2pdf.py book --part 2            # One part
python3 tools/md2pdf.py slides                   # All slide decks
python3 tools/md2pdf.py slides --notes           # Slide decks with the trainer notes
python3 tools/md2pdf.py labs --no-solutions      # Participant handout
python3 tools/md2pdf.py refcard                  # BitBake reference card
python3 tools/md2pdf.py file path/to/file.md     # Any Markdown file
python3 tools/md2pdf.py all                      # Everything
python3 tools/md2pdf.py all --check              # Validation only, no PDF
```

### Dependencies

- Python 3.10 or later, and Pandoc
- WeasyPrint: `pip install -r tools/requirements.txt`
- Node.js and Mermaid CLI: `npm install` in `tools/`. Mermaid CLI drives a Chrome or Chromium browser. The script uses the one of the system if it finds it, or the one that `PUPPETEER_EXECUTABLE_PATH` names
- DejaVu fonts

In a container that runs as root, set `MD2PDF_NO_SANDBOX=1`.

## 10. Writing conventions

- US English, active voice, and short sentences
- One H1 title per file, and sentence case for headings
- Variables, tasks, classes, and file names in code style
- Every code block names its language; every command shows the directory it runs in
- Every example is built on the 6.0 baseline before publication
- Callouts: **Note**, **Warning**, **Legacy LTS (5.0)**, and **Next release (6.1)**
- Facts that depend on a release cite the official documentation for that release

## 11. Source documents

`book/other/` holds local reference documents and is excluded from Git. They inform the topics covered and the teaching order. Text, figures, and exercises are original. [Appendix I](book/appendices/i-bibliography.md) credits each document, with its author, date, license, and use.

| Group in `book/other/` | Documents |
|---|---|
| Official manuals | `theyoctoproject.pdf` (6.1-tip), and the 2015 editions of `dev-manual.pdf`, `bsp-guide.pdf`, and `kernel-dev.pdf` |
| Training material | Bootlin slides and labs (`yocto-slides.pdf`, `yocto-*-labs.pdf`, `yocto-*-labs.tar.xz`), 2net, Yocto Project Developer Day 2017, NXP, AMD, Intel, and Timesys presentations |
| Vendor guides | NXP i.MX, Embedded Artists, VersaLogic, and an OpenWrt gateway manual |
| Books, papers, and theses | NCC Group security paper, P. Biskop's thesis, L. Harvie's book, and the Packt preview |

Many of these documents describe releases that are no longer supported. The technical content was therefore checked in the sources of release 6.0. Several documents are under "all rights reserved" or state no license: do not redistribute the folder.

## 12. Project choices

| Subject | Choice |
|---|---|
| Physical board for **HW** labs | Raspberry Pi 4 with `meta-raspberrypi` |
| OTA tool used in Lab 17 | RAUC |
| Format of the slides | One deck per part, generated from Markdown |
| License of the course material | To be chosen before publication |

## 13. References

- [Yocto Project documentation, 6.0](https://docs.yoctoproject.org/6.0/)
- [Yocto Project releases](https://www.yoctoproject.org/development/releases/)
- [Release information and migration guides](https://docs.yoctoproject.org/dev/migration-guides/index.html)
- [Migration notes for 5.3](https://docs.yoctoproject.org/dev/migration-guides/migration-5.3.html)
- [Migration notes for 6.0](https://docs.yoctoproject.org/dev/migration-guides/migration-6.0.html)
- [Migration notes for 6.1](https://docs.yoctoproject.org/dev/migration-guides/migration-6.1.html)
- [BitBake User Manual](https://docs.yoctoproject.org/bitbake/)
- [OpenEmbedded Layer Index](https://layers.openembedded.org/)
