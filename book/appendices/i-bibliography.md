# Appendix I. Annotated bibliography

This book was written from the sources of BitBake and OpenEmbedded-Core. The documents below helped to choose the topics and the order in which to teach them. No text, figure, or exercise was copied from them. The technical content was checked again in the sources of release 6.0, because many of these documents describe older releases.

The "License" column repeats what the document says about itself. "Not stated" means that we found no license in the file: ask the author before you reuse it.

## Local documents: official documentation

These files are in `book/other/`.

| Document | Author and date | License | Use in this book |
|---|---|---|---|
| *The Yocto Project*, release 6.1-tip (`theyoctoproject.pdf`, 2246 pages) | The Linux Foundation, December 23, 2026 | CC BY-SA 2.0 UK, in the manuals that it contains | Main list of topics, and the changes between releases. Statements were compared with the sources |
| *Yocto Project Development Manual* 1.6.3 (`dev-manual.pdf`) | Scott Rifenbark, 2010-2015 | CC BY-SA 2.0 UK | Order of the development topics. The content is obsolete |
| *Board Support Package Developer's Guide* 1.7.1 (`bsp-guide.pdf`) | Tom Zanussi and Richard Purdie, 2010-2015 | CC BY-NC-SA 2.0 UK | Topics of a BSP layer |
| *Linux Kernel Development Manual* 1.7.1 (`kernel-dev.pdf`) | Darren Hart, 2010-2015 | CC BY-SA 2.0 UK | Topics of Chapter 24 |

## Local documents: training material

| Document | Author and date | License | Use in this book |
|---|---|---|---|
| *Yocto Project and OpenEmbedded system development training* (`yocto-slides.pdf`, 335 slides) | Bootlin, December 28, 2026 | CC BY-SA 3.0 | Comparison of the course plan and of the depth of each topic |
| Practical labs for BeagleBone Black, BeaglePlay, i.MX93 FRDM, and STM32MP157 (`yocto-*-labs.pdf`), with their data (`yocto-*-labs.tar.xz`) | Bootlin, December 24, 2026 | CC BY-SA 3.0 | Comparison of the progression of the exercises. The labs of this book are different |
| *Getting started with Yocto Project* | Chris Simmonds, 2net, NDC TechTown 2022 | CC BY-SA 4.0 | Order of the first topics |
| *Yocto Project Developer Day: Intro to Yocto Project* (`ypdd-2017.10-ELCE-Prague-min.pdf`) | Jan-Simon Möller and Behan Webster, The Linux Foundation, October 26, 2017 | CC BY-SA 4.0 | Topics for beginners |
| *Embedded Linux Development Using Yocto*, course description EMBD-YOCTO 1.0 (`embd-yocto.pdf`) | AMD, November 2025 | All rights reserved | Comparison of the course plan |
| *Yocto Project Tools*, AMF-AUT-T2793 | Bryan Thomas, NXP, August 2017 | Not stated. Copyright NXP B.V. | Topics about vendor BSPs |
| *Introduction: Yocto Project 101*, AMF-AUT-T3891 | Bryan Thomas, NXP, October 2019 | Not stated. Copyright NXP B.V. | Same |
| *Developing Embedded Linux Devices Using the Yocto Project* (`Elce11_stewart.pdf`) | David Stewart, Intel, October 2011 | Not stated | History of the project |
| *Starting a Project with the Yocto Project Build System* | Timesys, 2015 | Not stated. Copyright Timesys Corp. | Questions at the start of a project |

## Local documents: vendor and product guides

| Document | Author and date | License | Use in this book |
|---|---|---|---|
| *i.MX Yocto Project User's Guide*, IMXLXYOCTOUG, L5.4.70_2.3.0 | NXP, December 31, 2020 | All rights reserved | Example of a vendor BSP with its own release cycle |
| *Working with Yocto to Build Linux*, revision V | Embedded Artists, 2021 | All rights reserved | Topics of board bring-up and deployment |
| *Yocto Linux User Guide* for Tetra, VL-EPC-2700 (`MEPC2700_USG.pdf`) | VersaLogic, January 2023 | All rights reserved | Example of the documentation of a board |
| *Configuration manual - OpenWRT*, gateway AG-1621 | Author shown as "Yogesh", March 9, 2025 | Not stated | Example of an industrial gateway based on OpenWrt |

## Local documents: books, papers, and theses

| Document | Author and date | License | Use in this book |
|---|---|---|---|
| *Improving Your Embedded Linux Security Posture with Yocto*, version 1.0 | Jon Szymaniak, NCC Group, August 27, 2018 | Not stated | List of security topics for Part VIII |
| *Practical User Management in Embedded Linux Using the Yocto Project*, degree thesis | Petter Biskop, Vasa, December 2025 | Not stated | Questions about users and permissions, [Section 26.4](../part-05-bsp-boot/26-init-system-integration.md#264-users-groups-file-ownership-and-static-ids) |
| *Mastering Embedded Linux Systems with the Yocto Project* | Lance Harvie, April 2024 according to the file | Not stated | Comparison of the table of contents |
| *Learning Embedded Linux Using the Yocto Project*, preview (`preview-9781784395193_A25251859.pdf`) | Alexandru Vaduva, Packt Publishing, June 2015 | All rights reserved | Comparison of the table of contents only |

> **Warning:** Do not redistribute the folder `book/other/` with this book. Several documents are under "all rights reserved", or do not state a license.

## Official online documentation

Read the version of your release: the site has a menu for it. The links open the current stable version unless the path contains `dev`.

| Document | Read it for |
|---|---|
| [Yocto Project documentation](https://docs.yoctoproject.org/) | Entry page of all the manuals |
| [Quick build](https://docs.yoctoproject.org/brief-yoctoprojectqs/index.html) | First build with the current tools |
| [Overview and concepts manual](https://docs.yoctoproject.org/overview-manual/index.html) | Vocabulary and workflow |
| [Reference manual](https://docs.yoctoproject.org/ref-manual/index.html) | Every variable, class, task, and QA message |
| [Development tasks manual](https://docs.yoctoproject.org/dev-manual/index.html) | Procedures |
| [BitBake user manual](https://docs.yoctoproject.org/bitbake/) | Syntax, fetchers, and execution |
| [BSP guide](https://docs.yoctoproject.org/bsp-manual/index.html) | Rules for a BSP layer |
| [Kernel development manual](https://docs.yoctoproject.org/kernel-dev/index.html) | Kernel metadata |
| [SDK manual](https://docs.yoctoproject.org/sdk-manual/index.html) | SDK and `devtool` |
| [Profiling and tracing manual](https://docs.yoctoproject.org/profile-manual/index.html) | Tools on the target |
| [Test environment manual](https://docs.yoctoproject.org/test-manual/index.html) | Tests of the project |
| [Security manual](https://docs.yoctoproject.org/security-manual/index.html) | CVE checks, SBOM, and hardening |
| [Contributor guide](https://docs.yoctoproject.org/contributor-guide/index.html) | Recipe style and patches |
| [Migration guides](https://docs.yoctoproject.org/dev/migration-guides/index.html) | Changes of each release |
| [Releases](https://www.yoctoproject.org/development/releases/) | Dates and support |
| [Layer Index](https://layers.openembedded.org/) | Search for a layer or a recipe |

## Related projects

| Project | Documentation |
|---|---|
| kas | [kas.readthedocs.io](https://kas.readthedocs.io/) |
| sbom-cve-check | [sbom-cve-check.readthedocs.io](https://sbom-cve-check.readthedocs.io/) |
| SPDX 3.0.1 | [Specification](https://spdx.github.io/spdx-spec/v3.0.1/) |
| RAUC | [rauc.readthedocs.io](https://rauc.readthedocs.io/) |
| SWUpdate | [sbabic.github.io/swupdate](https://sbabic.github.io/swupdate/) |
| Mender | [docs.mender.io](https://docs.mender.io/) |
| U-Boot | [docs.u-boot.org](https://docs.u-boot.org/) |
| systemd | [Manual pages](https://www.freedesktop.org/software/systemd/man/latest/) |
| Bootlin training | [Material and sources](https://bootlin.com/training/yocto/) |

## Sources

The versions used to check this book:

| Repository | Version |
|---|---|
| `openembedded-core` | Branch `wrynose`, 6.0.5. Branch `scarthgap` for the comparisons with 5.0 |
| `bitbake` | Branch 2.18 |
| `meta-yocto`, `meta-openembedded` | Branch `wrynose` |
