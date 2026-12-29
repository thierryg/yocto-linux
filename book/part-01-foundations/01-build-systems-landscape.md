# Chapter 1. Embedded Linux build systems

A build system for embedded Linux turns source code and policy into a product that you can flash, update, and support for years. This chapter defines what it must deliver, compares the main options, and gives criteria to choose one, including the cases where Yocto is the wrong answer.

## Objectives

After this chapter, you can:

- List the artifacts that a product release needs, beyond the image itself.
- Compare Yocto, Buildroot, OpenWrt, and Debian-based tools on facts that matter for a product.
- Estimate what Yocto costs in learning, hardware, and maintenance.
- Argue for or against Yocto for a given project.

## 1.1 What a build system must produce: toolchain, boot firmware, kernel, root filesystem, SDK, and compliance artifacts

The visible result is an image. The complete result is larger:

| Artifact | Consumer | Question it answers |
|---|---|---|
| Cross toolchain and C library | The build itself, then the SDK | Which compiler and which ABI is everything built with? |
| Boot firmware: SPL, TF-A, OP-TEE, U-Boot, or UEFI | The board | What runs before the kernel, and is it signed? |
| Kernel, device trees, and modules | The board | Which configuration and which patches are in the field? |
| Root filesystem | The product | Which packages, users, and services are installed? |
| Disk image and update bundle | Factory and fleet | How does the software reach the device, first and later? |
| SDK | Application developers | How do they build against the exact libraries of the target? |
| Debug symbols | Support team | Can you read a core dump from a two-year-old release? |
| License manifest, sources, SBOM, and CVE report | Legal, customers, and authorities | What is inside, under which terms, and with which known flaws? |

![The software parts of an embedded Linux system on the device, and the artifacts that stay with the manufacturer](../../illustrations/i1.1-system-anatomy.svg)

*Figure I1.1. Anatomy of an embedded Linux system.*

The parts of the first half run on the device. The parts of the second half stay with you, and they decide whether you can support the product. A project often starts with a script that produces the first half. The second half is what makes teams adopt a real build system.

Three properties apply to all artifacts:

- **Consistency.** The SDK, the symbols, and the SBOM must describe the same build as the image. If separate tools produce them, they drift apart.
- **Repeatability.** You must be able to rebuild last year's release, change one patch, and get last year's release plus one patch.
- **Traceability.** For each binary on the device, you can name the source, the patches, and the configuration.

## 1.2 Comparison of Yocto, Buildroot, OpenWrt, and Debian-based approaches

All these tools can boot a board. They differ in what they consider to be the unit of work.

- **Yocto Project.** The unit is the task of a recipe. You describe a distribution with metadata split into layers, and BitBake builds packages from source, then images from these packages. Every output is cached by the hash of its inputs.
- **Buildroot.** The unit is the image. You select packages in a Kconfig menu, and Make builds a toolchain and a root filesystem. It is easy to read from end to end. By design, it does not track what a configuration change affects: the user decides when to rebuild a package or everything.
- **OpenWrt.** The unit is a network device. It is a complete distribution with its own build system, configuration interface, and package feeds. Its strength is the quality of its networking stack and its long list of supported routers.
- **Debian-based tools.** The unit is a prebuilt Debian package. You assemble an image from the Debian archive and add your own packages. Isar does this with BitBake recipes and layers, but the packages come from Debian and follow Debian rules.

| Criterion | Yocto Project | Buildroot | OpenWrt | Debian-based |
|---|---|---|---|---|
| Base components | Built from source, or restored from your cache | Built from source | Built from source, or prebuilt with its image builder | Prebuilt binaries |
| Packages on the target | Optional: RPM, IPK, or DEB | None | APK since 25.12, opkg before | DEB |
| Dependency tracking after a change | Automatic, per task | Left to the user | Per package | Done by the Debian tools |
| Customization of a library's options | `PACKAGECONFIG` and append files | Kconfig options | Kconfig options | Rebuild the package yourself |
| Several products from one tree | Layers, distros, and machines | One `defconfig` for each product, with external trees | Targets and profiles | Image recipes |
| Vendor BSP support | Most SoC vendors publish layers | Upstream boards, some vendors | Network SoCs | Few vendors |
| Long-term branch | 4 years, new LTS every 2 years | 3 years, new LTS every 2 years since 2025.02 | Stable branches | At least 5 years with Debian LTS |
| Effort to be productive | Weeks | Days | Days, for a supported device | Days |

Two rows deserve attention. Automatic dependency tracking is the technical heart of Yocto, and [Part II](../part-02-bitbake-internals/00-introduction.md) explains it. The prebuilt model of Debian removes most of the build time, but you accept the compiler flags, the features, and the architectures that Debian selected.

> **Note:** Vendor support is a fact to check, not to assume. A vendor layer for an old release, with a kernel that nobody rebases, can cost more than no layer at all. [Section 19.5](../part-04-layers-distro-machine-image/19-machine-configuration.md) gives a method to assess one.

## 1.3 Selection criteria: product count, lifetime, team size, binary packages, and update strategy

Rank these criteria for your project before you compare tools.

**Product count.** With one board and one image, layers bring structure you do not need. With five boards, three customers, and two generations of hardware, the separation of machine, distro, and image prevents five copies of the same configuration. This is the strongest argument for Yocto.

**Lifetime.** Ask how long you must deliver security fixes, then compare with the support window of each option. If the product outlives the window, you need a migration path between releases, so the quality of the migration documentation matters as much as the length of the window. See [Chapter 39](../part-09-production-maintenance/39-maintenance-migration.md).

**Team size and skills.** Yocto needs at least one person who understands it well, and a second one to cover absences. A team of two application developers can operate Buildroot without a specialist.

**Binary packages.** If you must install or upgrade individual packages on devices in the field, Buildroot is excluded. If you want to reuse thousands of prebuilt packages, Debian is ahead. If you distribute complete images, this criterion loses its weight.

**Update strategy.** Image-based A/B updates work with every tool. The question is how much integration already exists: RAUC, SWUpdate, and Mender all publish Yocto layers. See [Chapter 37](../part-08-security-compliance/37-ota-updates.md).

Two more criteria often decide in practice:

- **What the SoC vendor supports.** If the vendor only validates its BSP with Yocto, another choice means that you own the integration of the boot firmware, GPU, and codecs.
- **Compliance work.** Customers ask for an SBOM and a vulnerability process. Check what the tool generates by itself, and what you would have to build around it.

```mermaid
flowchart TD
    A["New embedded Linux product"] --> B{{"Router or access point<br/>supported by OpenWrt?"}}
    B -->|Yes| OW["OpenWrt"]
    B -->|No| C{{"Is a standard Debian enough:<br/>features, size, architecture?"}}
    C -->|Yes| D{{"Can you accept<br/>Debian's build choices<br/>for the product life?"}}
    D -->|Yes| DB["Debian-based tool,<br/>such as Isar"]
    D -->|No| E
    C -->|No| E{{"Several products, boards,<br/>or variants?"}}
    E -->|Yes| Y["Yocto Project"]
    E -->|No| F{{"Vendor BSP only for Yocto,<br/>or package feeds, SDK, and<br/>caches needed?"}}
    F -->|Yes| Y
    F -->|No| G{{"Can the team invest<br/>weeks of learning?"}}
    G -->|"No, or no need"| BR["Buildroot"]
    G -->|"Yes, more products planned"| Y
```

*Figure D1.1. Build system decision tree.*

The tree gives a starting point, not a verdict. Confirm it with a two-week trial: build the vendor's reference image, add your application, change one kernel option, and rebuild. Measure the time spent on each step.

## 1.4 The real costs of Yocto: learning curve, disk, build time, and maintenance

**Learning curve.** The concepts are few, but they interact: operators, overrides, layers, tasks, and signatures. An experienced engineer typically needs days to change an existing product, weeks to write clean recipes, and months to design a distro and debug any failure. The hidden cost is imitation: teams that copy snippets without understanding override order create layers that nobody dares to change.

**Hardware.** The documentation of the current releases asks for at least 140 GB of free disk space and 32 GB of RAM. Section 3.1 gives the details. Build time depends on the cache more than on the CPU:

| Situation | What runs | Order of magnitude |
|---|---|---|
| First build, no cache | Toolchain, kernel, and every package | Hours |
| Clean build directory, warm shared state | Restore, image assembly | Minutes |
| Change in one application | A few tasks, image assembly | Minutes or less |
| Change in the C library or the compiler | Most of the target packages | Hours |

These are orders of magnitude to plan with. Measure your own on the machines that you will use.

**Maintenance.** This is the largest cost over the life of a product, and the easiest to forget in a quotation:

- Integrate point releases, and test them, several times a year.
- Triage new CVEs, every week or every month.
- Rebase kernel and U-Boot patches.
- Migrate to the next LTS, every two to four years.
- Keep the build infrastructure and its caches running.

Other tools have the same list. Yocto makes some items cheaper, because the SBOM, the CVE data, and the caches are built in. It does not remove them.

## 1.5 When not to use Yocto

Do not use Yocto when one of these statements describes your project:

- **You need a prototype this week.** Take the vendor's image or a Debian image, and validate the hardware and the idea first.
- **The product is a server or a PC in a box.** A standard distribution gives you binary updates and support that you would otherwise maintain yourself.
- **There is one simple product, a small image, and no plan for a second one.** Buildroot does this with less machinery.
- **The team only writes containers.** A minimal host from a supplier, with your application in containers, can be the better split. [Chapter 40](../part-09-production-maintenance/40-containers-virtualization.md) shows how to build this host with Yocto when you need to control it.
- **Nobody will own the build system.** Without an owner, the tree freezes on an end-of-life release. This is a risk with any tool, but Yocto makes it more visible, because the gap to close grows at each release.

The opposite mistake also exists: teams keep a hand-made script or a frozen vendor tree for ten years because a migration looks expensive. Compare the price of the migration with the price of answering a customer's vulnerability questionnaire by hand, for each release.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| Nobody can rebuild the version that is in the field | Image modified by hand, or unpinned sources | Move every change into the build system, and pin revisions |
| The project is late before the first feature | Yocto chosen for one simple board, without training | Reassess with Section 1.3, or start from the vendor's reference build |
| Upgrades are impossible | Direct edits in upstream or vendor layers | Move the changes to your own layer |
| Build time dominates each discussion | No shared cache, undersized machines | Set up shared state first ([Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md)) |
| The SBOM does not match the image | Separate tools produce them | Generate both from the same build |

## Summary

- A build system delivers an image, and also an SDK, symbols, manifests, and an SBOM that match it.
- Yocto tracks changes per task and separates concerns in layers. It pays off with several products and long lifetimes.
- Buildroot is simpler for one product, OpenWrt fits network devices, and Debian-based tools trade control for prebuilt packages.
- Maintenance costs more than the first build. Plan for an owner, for updates, and for migrations.

Practice starts with Chapter 3 and [Lab 1](../../labs/lab-01-first-build/README.md).

## Review questions

1. Name three artifacts of a release that never reach the device, and the problem that appears when each one is missing.
2. A change in a library's build options must reach all its users. What happens in Yocto, and what must the user do in Buildroot?
3. A company has one gateway today and plans four variants for different customers. Which criterion dominates the choice, and why?
4. Why is the length of the LTS window not enough to judge a tool for a product with a 12-year life?
5. Give two situations where a Debian-based image is a better choice than Yocto, and one constraint that would exclude it.
