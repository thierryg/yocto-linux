# Solution of Lab 8

The complete layer is in [`meta-acme`](meta-acme/README.md). Copy it out of the course folder before you use it:

```bash
cp -r $LABS/lab-08-layer-distro/solution/meta-acme $ACME
```

[`acme-gateway.conf.json`](acme-gateway.conf.json) describes the product for `bitbake-setup`. It must stay next to `meta-acme`, because it refers to the layer with a relative path. Replace the branch names in `rev` with commit hashes for a release.

## Answers

**Question 1.** The name is `meta-acme`. The line `BBFILE_COLLECTIONS += "meta-acme"` defines it. `create-layer` uses the name of the directory, but another layer refers to the collection name.

**Question 2.** `:remove` deletes the word from the final value, wherever it comes from. A derived distro that needs `wifi` cannot add it again. An opt-out only prevents the default, so a later file can still set the feature. It also states the intention: this default does not apply to the product.

**Question 3.** `busybox.inc` enables `CONFIG_RFKILL` when `DISTRO_FEATURES` contains `bluetooth` or `wifi`. You removed both, so its configuration and its signature changed. `bb.utils.contains` makes a signature depend on the tested features only, so a recipe that tests none of the removed features still comes from shared state. `os-release` and `base-files` also run again, because they use the name and version of the distro.

**Question 4.** It stops with `Can't be DISTRO and BSP type at the same time`. The machine belongs in a separate BSP layer, for example `meta-acme-bsp`, which Lab 11 describes.

**Question 5.** `test_signatures` fails, and the first changed task is `do_install` of `base-files`. Every user who adds the layer gets the notice, even with another distro. The solution adds the override `:acme`:

```bitbake
do_install:append:acme() {
    echo "Property of ACME. Authorized use only." >> ${D}${sysconfdir}/issue
}
```

## Notes

- `allow-empty-password`, `allow-root-login`, and `empty-root-password` are in the development image only. With the production image you see the login prompt, but you cannot log in.
- The layer sets no hash equivalence or shared state option. These belong to the build environment.
- `image-buildinfo` writes `/etc/buildinfo` in each image, with the distro version and the revision of each layer.
