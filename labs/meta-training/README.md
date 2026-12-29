# meta-training

Teaching layer shared by the labs of this course. It holds only what several labs use; the files specific to a lab are in the `starter/` and `solution/` folders of that lab.

| Recipe | Purpose |
|---|---|
| `training-hello` | Small C program with a shared library, used to observe tasks, packages, and patches |
| `training-image` | Minimal image with the program and an SSH server, for QEMU |

## Dependencies

- `openembedded-core`, branch `wrynose` (Yocto Project 6.0)

## Use

From the build directory:

```bash
bitbake-layers add-layer /path/to/labs/meta-training
bitbake training-image
```

`training-image` allows an empty root password. Never use it in a product.

## Maintenance

Send changes as merge requests to the repository that holds this course. The layer is released under the MIT license, see `COPYING.MIT`.
