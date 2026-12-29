# Lab 19. Solution

The complete product layer is in [`meta-acme-gateway`](meta-acme-gateway/README.md). There is more than one good solution: use this one to compare, not to copy.

To build it, use the setup of Step 2 with this layer in place of yours, and select the distro:

```bash
bitbake-config-build enable-fragment distro/acme-gateway
```

For the acceptance tests, add the following lines to a file and give it to BitBake with `-R`:

```bitbake
# testimage.conf
IMAGE_CLASSES += "testimage"
TEST_SUITES = "ping ssh acme_gateway"
TEST_RUNQEMUPARAMS = "slirp"
QEMU_USE_SLIRP = "1"
```

```bash
bitbake -R testimage.conf acme-gateway-image-dev
bitbake -R testimage.conf -c testimage acme-gateway-image-dev
```

## Answers

**Question 1.** `meta-acme` holds what every ACME product shares: the company distro, the common package group, and the base image. The product layer holds what only the gateway needs: its application, disk layout, slot selection, update configuration, and tests. A second product would add its own layer and leave `meta-acme` unchanged.

**Question 2.** `wic` adds the mount point to `/etc/fstab` of the copy that it writes in the disk image. The ext4 file in the bundle does not have this line. A new device mounts `/data`, and the same device after its first update does not. The solution writes `fstab` in the image recipe, and the layout copies the finished ext4 file with `rawcopy`.

**Question 3.** The development image requires the production recipe and only adds access: an SSH server and an empty password. The packages of the product come from the same shared state objects. The remaining risk is a fault that the extra packages hide, so a short manual test of the production image stays on the checklist.

**Question 4.** The revision of every layer and of BitBake, the configuration files, the exact source archives (a copy of `DL_DIR` or a source mirror), a build host or container that can still run the release, and the public certificates. The signing key is also needed to publish a fix. `release-check.sh` records the revisions; archiving the sources is a separate job in CI.

## Design notes

- The health check tests the application, not only the boot. An update that boots but breaks the product must roll back too.
- `acme-telemetry` writes a temporary file and renames it. A power cut leaves the old record or the new one.
- The service pings the watchdog only after a successful write, so a full or broken data partition becomes visible.
- The boot script saves the environment twice on the first boot. With a single copy on the disk, `fw_printenv` fails, RAUC cannot mark the slot as good, and the third reboot leaves slot A for no reason.
- `test_no_failed_unit` found a race that a manual boot did not show: `systemd-networkd-persistent-storage` sometimes started before `/var/lib` was writable. The image adds the missing `After=` line.
- `tmpfiles.d` creates `/data/telemetry`. An `ExecStartPre=` line with `install -d` would fail on this image: BusyBox in OE-Core is built without `install`.
- `DISTROOVERRIDES` contains `acme` and `acme-gateway`. Without it, the `:acme` appends of `meta-acme` would be ignored silently.
