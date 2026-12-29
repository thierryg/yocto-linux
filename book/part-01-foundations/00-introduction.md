# Part I: Foundations

This part answers four questions that come before any recipe: is Yocto the right tool, who maintains which piece of it, how do you get a first image, and where does everything land on disk. It is written for engineers who know embedded Linux but not OpenEmbedded, and for Yocto users who learned the tool before `bitbake-setup` and the retirement of the `poky` repository.

| Chapter | Subject |
|---|---|
| [1. Embedded Linux build systems](01-build-systems-landscape.md) | What a build system must deliver, and how to choose one |
| [2. Yocto Project architecture and ecosystem](02-architecture-ecosystem.md) | Projects, layers, releases, and support windows |
| [3. Host setup and first build](03-host-setup-first-build.md) | A working build host and a first image in QEMU |
| [4. Anatomy of a build directory](04-build-directory.md) | Every directory, and the variable that points to it |

One lab goes with this part: [Lab 1. First build and boot](../../labs/lab-01-first-build/README.md). All later labs reuse the build directory that it creates.

If you already ship products with Yocto, read Section 2.4 for the support dates, Section 3.2 for the new setup tool, and Section 4.3 for the directory changes since 5.0. Then go to [Part II](../part-02-bitbake-internals/00-introduction.md).
