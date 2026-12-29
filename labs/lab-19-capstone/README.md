# Lab 19. Capstone: industrial gateway

You assemble the work of the course into one product: a gateway with its own distro, application, A/B layout, signed updates, acceptance tests, and release evidence.

| | |
|---|---|
| **Chapter** | [Chapter 41](../../book/part-10-capstone/41-industrial-gateway.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | Labs [8](../lab-08-layer-distro/README.md), [9](../lab-09-ab-disk-image/README.md), [13](../lab-13-image-test/README.md), [15](../lab-15-sbom-cve/README.md), and [17](../lab-17-ab-update/README.md), and 40 GB of free disk space. The kernel is compiled from source |
| **Result** | Release checklist complete |

This lab gives requirements, not commands. Work in teams of two or three, for two days. `$LABS` is the path to the `labs/` folder, and `$LAYERS` the directory that holds `openembedded-core`.

## Requirements

| ID | Requirement | Evidence |
|---|---|---|
| R1 | Product policy is in a distro, `acme-gateway`, based on `acme` | `bitbake-getvar DISTRO_FEATURES` |
| R2 | The application runs as its own user, restarts after a failure, and is supervised by a watchdog | Unit file, `systemd-analyze security` |
| R3 | The root file system is read-only, and all state is in `/data` | Acceptance test |
| R4 | The disk has two slots, and a slot contains its own kernel | Partition table |
| R5 | Only signed bundles are installed, and a bad update rolls back without help | Demonstration |
| R6 | No signing key is in a layer | Review, `git grep` |
| R7 | Tests run without a person | `testimage` report |
| R8 | Each release has a manifest, an SBOM, and a CVE report | Release directory |
| R9 | The production image has no SSH server, no debug tool, and no empty password | `release-check.sh` |

## Step 1. Design before you build

Draw the layers, the partition table, and the boot sequence. Write down which requirement each part covers.

**Question 1.** Which parts belong in `meta-acme`, and which in a product layer?

## Step 2. Prepare the setup

Copy the solutions of Labs 8 and 9 over each other to get a complete `meta-acme`, then create your layer:

```bash
mkdir -p $LAYERS/acme
cp -r $LABS/lab-08-layer-distro/solution/meta-acme $LAYERS/acme/
cp -r $LABS/lab-09-ab-disk-image/solution/meta-acme $LAYERS/acme/
bitbake-layers create-layer $LAYERS/acme/meta-acme-gateway
bitbake-layers add-layer $LAYERS/acme/meta-acme
bitbake-layers add-layer $LAYERS/meta-rauc
bitbake-layers add-layer $LAYERS/acme/meta-acme-gateway
```

Create development keys in the build directory, outside the layers:

```bash
$LABS/lab-17-ab-update/starter/gen-keys.sh acme-keys
```

## Step 3. Build the product

Write, in this order, and check each one before the next:

1. The distro `acme-gateway`.
2. The application `acme-telemetry`: it writes a JSON record in `/data/telemetry` every 5 seconds and notifies systemd.
3. The health check, which must succeed before RAUC marks the slot as good.
4. The images `acme-gateway-image` (production) and `acme-gateway-image-dev` (tests).
5. The bundle `acme-gateway-bundle`.

**Question 2.** The disk image and the update bundle must install the same root file system. What happens if the `.wks.in` file declares a mount point for the data partition?

## Step 4. Test it

Write the acceptance tests for R2, R3, and R5 as an OEQA module, and run them on `acme-gateway-image-dev`. Then demonstrate an update and a rollback by hand, as in Lab 17.

**Question 3.** The tests run on an image that is not the one you ship. What limits the risk?

## Step 5. Release it

Build with a release number, then collect the evidence:

```bash
echo 'ACME_RELEASE = "1.0.0"' >> conf/local.conf
bitbake-config-build enable-fragment core/yocto/sbom-cve-check
bitbake acme-gateway-image acme-gateway-bundle
$LABS/lab-19-capstone/release-check.sh release-1.0.0
```

Handle each line that starts with `FAIL`. Triage the CVE report as in Lab 15.

**Question 4.** Two years from now, a customer reports a problem on release 1.0.0. What do you need in order to rebuild exactly that release?

## Step 6. Design review

Present the product to another team in 15 minutes: architecture, one design decision that you hesitated on, update demonstration, and open risks. The other team uses the [release checklist](../../book/appendices/f-checklists.md).

## Check your work

```bash
$LABS/lab-19-capstone/verify.sh
```

## Clean up

```bash
bitbake-config-build disable-fragment core/yocto/sbom-cve-check
bitbake-layers remove-layer meta-acme-gateway
bitbake-layers remove-layer meta-rauc
bitbake-layers remove-layer meta-acme
rm -rf acme-keys
sed -i -e '/ACME_RELEASE/d' -e '/acme-gateway/d' conf/local.conf
```
