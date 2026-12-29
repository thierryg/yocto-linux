# Appendix G.1. Answers to the review questions of Part I

## Chapter 1

1. Debug symbols: you cannot read a core dump from the field. The SDK: application developers build against other library versions. The SBOM and the CVE report: you cannot answer a customer who asks if a flaw affects the product. The license manifest and the sources are also correct answers.
2. In Yocto, the change modifies the signature of the library, so BitBake rebuilds it and the recipes that depend on it. In Buildroot, the user must know which packages use the library and rebuild them, or run a complete clean build.
3. The product count. The common part must exist once, and each variant must only add its differences. Layers, distros, and machines do this; separate configurations drift apart.
4. No community window covers 12 years, so the product must migrate several times. The quality of the migration path, the documentation, and the vendor support decide the real cost.
5. A product close to a PC, or a prototype that needs many prebuilt packages quickly. A strict size limit, an architecture that Debian does not support, or the need for specific compiler options excludes it.

## Chapter 2

1. The exact revision of each repository (6.0 is a moving branch), the list of the other layers with their revisions, and the configuration: machine, distro, image, and local settings.
2. The init system belongs to the distro, because it is a policy for all products. The serial console belongs to the machine, because it depends on the board. The applications belong to the image recipe, because they define one product.
3. The fix is already in `master`. It must also be in the newer stable branch, 6.1. Somebody then sends it to the list with the `wrynose` prefix, and the stable maintainer tests and merges it. Meanwhile, carry the patch in your layer in a `.bbappend` file, with an `Upstream-Status` line.
4. The LTS release 6.0, supported until April 2030. The commitment lasts until January 2032, so the first migration must be finished before April 2030. The next LTS is expected in 2028, which leaves about two years for the work.
5. All its changes to other recipes depend on a condition: its own machine, distro, or a feature that the user selects. `yocto-check-layer` verifies this by comparing the signatures with and without the layer.

## Chapter 3

1. The native tools are compiled with the compiler of the host and linked with its C library, and some tools of the host run directly. A newer compiler can refuse old code, and an old one can lack a feature.
2. The configuration refers to branches, which moved during the month. Put a tag or a commit in the `rev` field of each source.
3. The build directory has another absolute path in the CI container. Mount it at the same path everywhere, or give each environment its own `TMPDIR` and share only `DL_DIR` and `SSTATE_DIR`.
4. When the host compiler is missing or too old. The basic `buildtools` archive replaces tools such as Git, tar, and Python, but it has no compiler.
5. Nearly everything will be built from source, which takes hours. Check that the mirror is configured and reachable, then check what makes your signatures different: another release revision, distro, or compiler flags.

## Chapter 4

1. `package_ipk`. The distro file is read after `local.conf`, and the last `=` assignment wins. A distro that wants to leave the choice open uses `?=`.
2. `sources/`: was the file unpacked? `image/`: did `do_install` copy it? `packages-split/`: which package received it? The logs in `temp/` explain each step.
3. Packages for the CPU tuning can be shared by all machines that use this tuning. Packages of the second directory depend on the machine, for example the kernel, so another machine must not reuse them.
4. `tmp/` first: shared state restores it in minutes. Then `sstate-cache/`, preferably only the old objects: a rebuild takes hours, unless a mirror has them. `downloads/` last, because some sources may no longer exist upstream.
5. The command deletes the source archives from the common directory. A build that runs at the same time can fail, and all others must download the files again, if they still exist.
