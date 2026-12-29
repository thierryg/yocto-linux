# Lab handbook

The 19 labs of the course follow the chapters of the [book](../book/00-front-matter.md). Each one ends with a result that you can verify.

## Requirements

| Item | Minimum | Comfortable |
|---|---|---|
| Host | A Linux distribution supported by Yocto Project 6.0, or a container of one | Ubuntu 24.04 or Debian 13 |
| Processor | 4 cores | 16 cores or more |
| Memory | 16 GB, with reduced parallelism | 32 GB or more |
| Free disk space | 100 GB with a shared state mirror | 250 GB, on an SSD |
| Network | Access to the source servers, or a local mirror | Access to the public shared state cache |

The left column relies on the shared state mirror. The project itself asks for 32 GB of memory and 140 GB of disk for builds from source. You do not need `root` access after the installation of the host packages, and you do not need KVM: the labs emulate a 64-bit Arm machine.

> **Note:** For a class, fill `DL_DIR` and `SSTATE_DIR` on each machine, or on a local server, before the first day. Otherwise, the first build uses most of the day.

## Setup

1. Clone the repository of this course, and define the variable that all instructions use:

   ```bash
   export LABS=$HOME/yocto-course/labs    # Adapt the path
   ```

2. Do [Lab 1](lab-01-first-build/README.md). It installs the host packages, creates the build directory, and boots the first image. All other labs reuse this build directory.

3. Add the teaching layer. Several labs build its recipe `training-hello` and its image `training-image`:

   ```bash
   # In the build directory, with the build environment loaded
   bitbake-layers add-layer $LABS/meta-training
   ```

Read the [README of the layer](meta-training/README.md) for its content. Work in your own Git branch, so that you can return to the original files with `git checkout`.

## How a lab is organized

| File | Content |
|---|---|
| `README.md` | Instructions and questions |
| `starter/` | Files to copy at the start, when the lab needs them |
| `solution/` | Answers and complete files. Try first, then compare |
| `verify.sh` | Automatic check. It prints `PASS` or `FAIL` lines, and returns 1 on failure |

Run `verify.sh` in the build directory, with the build environment loaded. Do the "Clean up" section at the end: some labs break things on purpose.

## List of labs

Labs marked **HW** need a physical board for their last steps. Their build steps work without one.

| Lab | Chapters | Verifiable result |
|---|---|---|
| [1. First build and boot](lab-01-first-build/README.md) | 3, 4 | Login prompt in QEMU |
| [2. Predict the value](lab-02-predict-value/README.md) | 5, 6 | Predictions confirmed with `bitbake-getvar` |
| [3. Explore the task graph](lab-03-task-graph/README.md) | 7 | Critical path of an image identified |
| [4. Find an unexpected rebuild](lab-04-unexpected-rebuild/README.md) | 9 | Faulty variable found with `bitbake-diffsigs` |
| [5. Write a recipe from scratch](lab-05-recipe/README.md) | 10, 11 | Package installed and running on target |
| [6. Write a reusable class](lab-06-reusable-class/README.md) | 12, 13 | Two recipes share the class |
| [7. Patch with devtool](lab-07-devtool-patch/README.md) | 15 | Clean patch in the layer, with `Upstream-Status` |
| [8. Create a product layer and distro](lab-08-layer-distro/README.md) | 17, 18 | `yocto-check-layer` passes |
| [9. Build an A/B disk image](lab-09-ab-disk-image/README.md) | 20, 21 | Partition table matches the specification |
| [10. Kernel fragment and external module](lab-10-kernel-module/README.md) | 24 | Module autoloads at boot |
| [11. BSP layer for a board](lab-11-bsp-layer/README.md) (**HW**) | 19, 23, 25 | Board boots the custom machine |
| [12. SDK and remote debugging](lab-12-sdk-debug/README.md) | 27, 28 | Breakpoint hit on target |
| [13. Automated image test](lab-13-image-test/README.md) | 30 | Custom OEQA test passes in `testimage` |
| [14. CI pipeline with shared cache](lab-14-ci-cache/README.md) | 31 | Second run restores tasks from sstate |
| [15. SBOM and CVE triage](lab-15-sbom-cve/README.md) | 33, 34 | Report with justified `CVE_STATUS` entries |
| [16. Signed FIT image and `dm-verity`](lab-16-signed-fit-verity/README.md) | 36 | Modified image is rejected |
| [17. A/B update with rollback](lab-17-ab-update/README.md) | 37 | Failed update returns to the previous slot |
| [18. Migrate a layer from 5.0 to 6.0](lab-18-migration/README.md) | 39 | Layer builds without deprecation warnings |
| [19. Capstone: industrial gateway](lab-19-capstone/README.md) | 41 | Release checklist complete |
