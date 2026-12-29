# meta-acme

Product layer of the ACME gateways. It holds the distro policy, the package groups, and the images. Hardware support stays in BSP layers.

| Item | Purpose |
|---|---|
| `conf/distro/acme.conf` | Distro `acme`: features, versions, and identity |
| `acme-image` | Production image |
| `acme-image-dev` | Production image with SSH and an empty root password |
| `packagegroup-acme-base` | Runtime packages common to all products |

## Dependencies

- `openembedded-core`, branch `wrynose` (Yocto Project 6.0)

## Use

From the build directory:

```bash
bitbake-layers add-layer /path/to/meta-acme
bitbake-config-build enable-fragment distro/acme
bitbake acme-image
```

## Patches

Send patches as merge requests to the repository of this layer, with a `Signed-off-by` line.

Maintainer: ACME Platform Team <platform@acme.example>

## License

The metadata is released under the MIT license, see `COPYING.MIT`.
