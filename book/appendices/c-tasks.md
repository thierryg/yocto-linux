# Appendix C. Task reference

This appendix lists the tasks of OE-Core 6.0: when they run, what they produce, and whether shared state can restore them. The last point decides how expensive a rebuild is. `bitbake -c listtasks <recipe>` prints the tasks of one recipe.

## Reading the tables

- **sstate** says "yes" when the task has a `_setscene` variant. BitBake can then restore the result instead of running the task ([Section 9.3](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md#93-shared-state-objects-setscene-tasks-and-relocation)).
- The names have no `do_` prefix, as in `bitbake -c <task>`. Dependencies in the metadata need the prefix.

## Normal recipe tasks

| Task | Work | Main output | sstate |
|---|---|---|---|
| `recipe_qa` | Checks on the recipe metadata | - | yes |
| `fetch` | Download the sources. Has network access | `DL_DIR` | no |
| `unpack` | Extract the sources and copy the local files | `UNPACKDIR` | no |
| `patch` | Apply the patches | `S` | no |
| `prepare_recipe_sysroot` | Install the dependencies for this recipe | `RECIPE_SYSROOT`, `RECIPE_SYSROOT_NATIVE` | no |
| `deploy_source_date_epoch` | Record the source date for reproducible output | `WORKDIR` | yes |
| `configure` | Run the configuration step of the project | `B` | no |
| `compile` | Compile | `B` | no |
| `install` | Install in a staging directory, under `pseudo` | `D` | no |
| `populate_sysroot` | Publish headers and libraries for other recipes | `tmp/sysroots-components/` | yes |
| `package` | Split `D` into packages, strip, find library dependencies | `PKGDEST` | yes |
| `packagedata` | Publish the package data for other recipes | `tmp/pkgdata/` | yes |
| `package_qa` | Checks on the packages | - | yes |
| `package_write_rpm`, `package_write_ipk`, `package_write_deb` | Write the packages | `tmp/deploy/` | yes |
| `populate_lic` | Collect the license texts | `tmp/deploy/licenses/` | yes |
| `deploy` | Publish files that are not packages, such as a bootloader | `DEPLOY_DIR_IMAGE` | yes |
| `build` | No work. Default target that depends on the others | - | no |

See [Chapter 11](../part-03-recipes-packaging/11-task-pipeline.md) for each step, and [Section 7.3](../part-02-bitbake-internals/07-execution-engine.md#73-dependency-types-depends-rdepends-depends-rdepends-deptask-rdeptask-and-recrdeptask) for the dependencies between recipes.

## SPDX and vulnerability tasks

`create-spdx` is in the default distro setup of 6.0. See [Chapter 33](../part-08-security-compliance/33-sbom.md) and [Chapter 34](../part-08-security-compliance/34-vulnerability-management.md).

| Task | Work | sstate |
|---|---|---|
| `create_recipe_spdx` | Document of the recipe | yes |
| `create_spdx` | Document of the build of the recipe | yes |
| `create_package_spdx` | Documents of the packages | yes |
| `create_recipe_sbom` | SBOM of one recipe, on request | yes |
| `create_rootfs_spdx`, `create_image_spdx` | Documents of an image | yes |
| `create_image_sbom_spdx` | Final SBOM of the image | yes |
| `sbom_cve_check` | Vulnerability report of an image. Needs the class `sbom-cve-check` | yes |
| `sbom_cve_check_recipe` | Same for one recipe. Needs `sbom-cve-check-recipe` | yes |
| `generate_vex` | VEX data. Needs the class `vex` | no |

## Image and SDK tasks

An image recipe has no `package` step. It runs these tasks ([Section 20.4](../part-04-layers-distro-machine-image/20-images-rootfs.md#204-root-filesystem-construction-package-manager-post-install-scripts-and-post-process-commands)):

| Task | Work | sstate |
|---|---|---|
| `rootfs` | Install the packages, run the post-processing commands | no |
| `image_qa` | Run the checks of `IMAGE_QA_COMMANDS` | yes |
| `image` | Run `IMAGE_PREPROCESS_COMMAND` | no |
| `image_<type>` | Create one format, such as `image_ext4` or `image_wic`. Generated from `IMAGE_FSTYPES` | no |
| `rootfs_wicenv` | Write the variables that `wic` reads | no |
| `image_complete` | Publish the images, run `IMAGE_POSTPROCESS_COMMAND` | yes |
| `write_qemuboot_conf` | Write the file that `runqemu` reads | no |
| `populate_sdk` | Build the standard SDK installer | yes |
| `populate_sdk_ext` | Build the extensible SDK | no |
| `testimage`, `testsdk`, `testsdkext` | Run the tests | no |
| `testexport` | Export the tests to run elsewhere | no |

## Kernel tasks

These tasks come from `kernel` and `kernel-yocto` ([Chapter 24](../part-05-bsp-boot/24-linux-kernel.md)). A kernel recipe that does not inherit `kernel-yocto` does not have the ones marked with a star.

| Task | Work |
|---|---|
| `symlink_kernsrc` | Link the shared source directory |
| `kernel_checkout` * | Prepare the branch |
| `validate_branches` * | Check that the revisions are in the branches |
| `kernel_metadata` * | Collect the `.scc` and `.cfg` files |
| `kernel_configme` * | Merge the fragments into a `.config` |
| `kernel_configcheck` * | Report the options that were refused |
| `kernel_version_sanity_check` * | Compare the source with `LINUX_VERSION` |
| `compile_kernelmodules` | Compile the modules |
| `shared_workdir` | Publish the build files that external modules need |
| `sizecheck` | Compare the image with `KERNEL_IMAGE_MAXSIZE` |

## Tasks to run by hand

No normal build runs these tasks. Call them with `bitbake -c <task> <recipe>`.

| Task | Use |
|---|---|
| `listtasks` | List the tasks |
| `clean` | Delete the work files, the stamps, and the published files |
| `cleansstate` | `clean`, and delete the shared state of the recipe |
| `cleanall` | `cleansstate`, and delete the downloads |
| `checkuri` | Check that the sources can be reached |
| `devshell` | Shell in the source directory with the environment of the build |
| `pydevshell` | Python console with the datastore `d` |
| `menuconfig` | Change the configuration of the kernel, U-Boot, or BusyBox |
| `savedefconfig` | Write a minimal `defconfig` |
| `diffconfig` | Write a fragment with your changes |
| `update_crates` | Refresh the crate list of a Rust recipe |
| `update_modules` | Refresh the module list of a Go recipe |

> **Warning:** `cleansstate` and `cleanall` delete files that other builds may use when `SSTATE_DIR` and `DL_DIR` are shared. To force a rebuild, use `bitbake -C <task>` instead.

## Tasks added by optional classes

| Class | Tasks | Purpose |
|---|---|---|
| `ptest` | `configure_ptest_base`, `compile_ptest_base`, `install_ptest_base` | Build the package tests |
| `archiver` | `ar_original`, `ar_patched`, `ar_configured`, `ar_recipe`, `deploy_archives` | Deliver the sources |
| `rm_work` | `rm_work`, `rm_work_all` | Free disk space |
| `kernel-fit-image` | `compile`, `deploy` | Build a FIT image from the kernel artifacts |
| `uki` | `uki` | Build a unified kernel image |
| `overlayfs` | `create_overlayfs_units` | Write the mount units |

## Flags that change how a task runs

| Flag | Effect |
|---|---|
| `[nostamp]` | The task runs in every build |
| `[noexec]` | The task stays in the graph but does nothing |
| `[network]` | The task can use the network |
| `[fakeroot]` | The task runs under `pseudo` |
| `[umask]` | File mode mask of the task |
| `[lockfiles]` | Only one task at a time holds the file |
| `[number_threads]` | Limit for this task in the whole build |

The dependency flags and the signature flags are on the [reference card](../../refcard/bitbake-refcard.md#task-flags).
