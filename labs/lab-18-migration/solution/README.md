# Lab 18. Solution

The migrated layer is in [`meta-acme`](meta-acme/README.md). Compare it with yours:

```bash
diff -r $LABS/lab-18-migration/solution/meta-acme $LAYER
```

## Answers

**Question 1.** Twelve changes. The last column gives the moment when you notice each one:

| Construct in 5.0 | Change | Detected |
|---|---|---|
| `LAYERSERIES_COMPAT = "scarthgap"` | `wrynose` | When you add the layer |
| `INHERIT += "cve-check"` | Remove it | Configuration parse |
| `DISTRO_FEATURES_BACKFILL_CONSIDERED` | `DISTRO_FEATURES_OPTED_OUT` | Configuration parse |
| `wic/acme-gateway.wks` | `files/wic/acme-gateway.wks` | Sanity check |
| `S = "${WORKDIR}"` | `S = "${UNPACKDIR}"` | Recipe parse |
| `SUMMARY="..."` | Spaces around `=` | Recipe parse, warning |
| Git URL without branch | `branch=master` | Recipe parse |
| `busybox_1.36.1.bbappend` | `busybox_%.bbappend` | End of the parse |
| `${WORKDIR}/acme-status.sh` | `${UNPACKDIR}/acme-status.sh` | `do_install` |
| `S = "${WORKDIR}/git"` | Delete the line | `do_unpack` |
| `debug-tweaks` | Three separate features | When you build the image |
| `DISTRO_FEATURES` | Opt out of the new defaults | **Never** |

**Question 2.** Nothing about the content. The value is a statement by the maintainer, not a test. Change it at the start because you cannot work without it, but merge the branch only when the migration is finished.

**Question 3.** First the configuration: the missing class and the renamed variable. Then the sanity check: the `.wks` file. Then the recipes: `S`, the missing branch, and the space warning. Last, the append without recipe. Each stage needs the result of the previous one, so BitBake stops at the first stage that fails.

**Question 4.** The fragment `core/yocto/sbom-cve-check`. It is a setting of the build, not of the product: the check downloads vulnerability databases, and its result changes every day. Enable it in the CI job that produces the report:

```bash
bitbake-config-build enable-fragment core/yocto/sbom-cve-check
```

**Question 5.** `do_install` of `acme-status` fails, because the script is no longer in `${WORKDIR}`. `do_unpack` of `serialcheck` fails with a clear message: the recipe should remove the assignment of `S`. The parser does not know which files a shell function reads, and the check of `S = "${WORKDIR}/git"` runs in the unpack task.

**Question 6.** `debug-tweaks` is not a valid feature anymore, so the `image` class skips the recipe. A skipped recipe is a normal case during a parse, for example when a distro feature is missing. BitBake shows the reason only when somebody asks for the recipe. Build every image in CI, and do not trust the parse alone.

**Question 7.** With the starter values, OE-Core adds `3g`, `alsa`, `bluetooth`, `debuginfod`, `multiarch`, `nfc`, `nfs`, `opengl`, `ptest`, `vulkan`, `wayland`, `wifi`, `x11`, and `zeroconf`. The gateway needs none of them to work. `multiarch` and `ptest` are a choice (Question 8). The correction in `acme.conf`:

```bitbake
DISTRO_FEATURES = "acl ext2 ipv4 ipv6 ldconfig multiarch pci ptest seccomp vfat xattr"
DISTRO_FEATURES_OPTED_OUT = "*"
```

`usbhost` disappears: it is only a machine feature in 6.0. `systemd` and `usrmerge` come from `INIT_MANAGER`.

**Question 8.** To keep them: `ptest` lets you run the tests of each package on the target, and `multiarch` keeps the default options of the toolchain. To remove them: `ptest` compiles the tests of many recipes, which makes the build longer. The packages with the tests are not in the image unless you install them.

**Question 9.** In 5.0, the image would use SysVinit. In 6.0, it would silently change to systemd. The line made the old choice explicit, so nothing changed.

**Question 10.** Compare the package lists and sizes with `buildhistory-diff`. Compare the services that are enabled, and the persistence of the logs and data after a reboot. Compare the open ports and the kernel configuration. Then test the update from release 1.4 and the rollback, on hardware.
