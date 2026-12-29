# Part IX: Production and maintenance

The first release of a product takes months. Its maintenance takes years. This part covers what happens after the features work: make builds and devices faster and smaller, stay on a supported release, and decide what belongs in the image and what belongs in containers. It is written for engineers who own a product line and its build system.

| Chapter | Subject |
|---|---|
| [38. Build and target performance](38-performance.md) | Measure, then reduce build time, boot time, and footprint |
| [39. Long-term maintenance and migration](39-maintenance-migration.md) | Update policy, and a method to move from 5.0 to 6.0 |
| [40. Containers and virtualization](40-containers-virtualization.md) | Container engines on the target, and OCI images built with OpenEmbedded |

One lab goes with this part: [Lab 18. Migrate a layer from 5.0 to 6.0](../../labs/lab-18-migration/README.md).

Chapter 38 assumes [Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md) (shared state). Chapter 39 assumes [Part III](../part-03-recipes-packaging/00-introduction.md) and [Part IV](../part-04-layers-distro-machine-image/00-introduction.md), because a migration touches recipes, layers, and the distro.
