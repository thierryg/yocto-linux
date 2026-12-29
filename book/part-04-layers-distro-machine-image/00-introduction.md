# Part IV: Layers, distro, machine, and image

Parts II and III explained how BitBake works and how one recipe becomes packages. This part explains how to organize many recipes into a product: which layer holds what, which policy applies to every package, which hardware the build targets, and what the final disk contains.

It is written for engineers who own a product configuration, or who inherit one from a vendor and must decide what to keep. The recurring question is where a setting belongs. A line in the wrong place still builds, and the cost appears later, when a second product or a new release arrives.

| Chapter | What you learn |
|---|---|
| [17. Layer design](17-layer-design.md) | Split BSP, distro, and application metadata, and validate a layer |
| [18. Distro configuration](18-distro-configuration.md) | Define your own policy instead of shipping Poky |
| [19. Machine configuration](19-machine-configuration.md) | Read, write, and judge the description of a board |
| [20. Images and root filesystems](20-images-rootfs.md) | Choose the content and format of an image, and keep state out of the root filesystem |
| [21. Storage layout with WIC](21-wic-storage-layout.md) | Describe a partitioned disk, with A/B slots, and flash it |
| [22. Configuration at scale](22-configuration-at-scale.md) | Handle fragments, several configurations in one build, and product variants |

Two labs apply these chapters. [Lab 8](../../labs/lab-08-layer-distro/README.md) creates the product layer `meta-acme` and its distro. [Lab 9](../../labs/lab-09-ab-disk-image/README.md) adds an A/B disk image to it. The capstone project reuses both results, so keep them. Chapter 22 has no lab.
