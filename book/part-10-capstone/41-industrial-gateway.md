# Chapter 41. Industrial gateway, end to end

This chapter follows one product from its requirements to its first release: a gateway that reads machines on a factory network and sends their state to a server. The complete layer is in the solution of [Lab 19](../../labs/lab-19-capstone/README.md).

## Objectives

After this chapter, you can:

- Derive layers, features, and a disk layout from product requirements.
- Explain how the health check, the bootloader, and the update client share responsibility for a rollback.
- Build a release pipeline that produces evidence as well as binaries.
- Run a design review with a checklist.

## 41.1 Requirements and architecture

A build system does not start with recipes. It starts with constraints that somebody signed. For the ACME gateway:

| Requirement | Consequence for the build | Chapter |
|---|---|---|
| Ten years in the field | LTS release, planned migrations, archived sources | [39](../part-09-production-maintenance/39-maintenance-migration.md) |
| No technician on site | A/B slots, automatic rollback, watchdog | [37](../part-08-security-compliance/37-ota-updates.md) |
| Power can fail at any time | Read-only root, atomic writes in one data partition | [20](../part-04-layers-distro-machine-image/20-images-rootfs.md) |
| Connected product sold in the EU | SBOM, vulnerability handling, signed updates | [33](../part-08-security-compliance/33-sbom.md), [34](../part-08-security-compliance/34-vulnerability-management.md) |
| Two board suppliers | Machine kept apart from distro and image | [19](../part-04-layers-distro-machine-image/19-machine-configuration.md) |
| Application team of six people, new to Yocto | SDK, and a layer that they own | [27](../part-06-application-development/27-sdk.md) |

Each line removes options. Ten years in the field excludes a vendor BSP that is stuck on an old release. "No technician" excludes package updates on the device, because a half-finished transaction has no automatic way back.

```mermaid
flowchart TB
    subgraph SRV["Company side"]
        CI["CI: build, test, sign"]
        HSM["Signing key in an HSM"]
        UPD["Update server"]
        CI --- HSM
        CI --> UPD
    end
    subgraph DEV["Gateway"]
        BOOT["U-Boot<br/>slot selection and attempt counters"]
        SA["Slot A<br/>kernel and read-only root"]
        SB["Slot B<br/>kernel and read-only root"]
        RAUC["RAUC<br/>checks and writes bundles"]
        APP["acme-telemetry"]
        HEALTH["acme-health"]
        DATA[("Data partition")]
        BOOT --> SA
        BOOT -.-> SB
        SA --> APP
        SA --> RAUC
        APP --> DATA
        HEALTH -->|checks| APP
        HEALTH -->|allows mark-good| RAUC
        RAUC -->|writes the inactive slot| SB
        RAUC -->|sets the boot order| BOOT
    end
    UPD -->|signed bundle| RAUC
```

*Figure D41.1. Product architecture. Slot A is active in this example.*

Write the reasons for each choice in a short architecture decision record, next to the layer. In year six, "why U-Boot counters and not a watchdog in the SoC?" has nobody left to answer it.

## 41.2 Layers, distro, and machine for the product

The product uses four groups of layers, ordered by who changes them:

| Layer | Owner | Changes when |
|---|---|---|
| `openembedded-core`, `meta-rauc` | Upstream | You take a point release |
| BSP layer of the board | Hardware team or supplier | The board changes |
| `meta-acme` | Platform team | Company policy changes |
| `meta-acme-gateway` | Product team | The product changes |

The distro extends the company policy rather than repeating it:

```bitbake
# conf/distro/acme-gateway.conf
require conf/distro/acme.conf

DISTRO = "acme-gateway"
ACME_RELEASE ?= "1.0.0-dev"
DISTRO_VERSION = "${ACME_RELEASE}"

# Appends written for the "acme" distro must still apply.
DISTROOVERRIDES = "acme:acme-gateway"

DISTRO_FEATURES:append = " rauc"
```

`DISTROOVERRIDES` defaults to the value of `DISTRO`. A derived distro that forgets this line loses every `:acme` append of the company layer, without a warning.

> **Warning:** `DISTRO_VERSION` enters the signature of the recipes that use it, such as `os-release`. A release number that changes for each CI run is acceptable there, because few tasks depend on it. Do not use it in a compile task: see [Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md).

The lab uses `qemuarm64` directly. A real board gets its own machine file in the BSP layer, and the product layer never names a machine except in an override:

```bitbake
# conf/machine/acme-gw1.conf, in the BSP layer
#@TYPE: Machine
#@NAME: ACME GW1
#@DESCRIPTION: Gateway board, first generation

require conf/machine/include/arm/armv8a/tune-cortexa53.inc

MACHINE_FEATURES = "ext2 rtc serial usbhost vfat"
KERNEL_IMAGETYPE = "Image"
KERNEL_DEVICETREE = "acme/acme-gw1.dtb"
SERIAL_CONSOLES = "115200;ttyS0"
```

The test of a good separation is a question: can the second supplier's board be added without a change in `meta-acme-gateway`? If the answer is no, a hardware detail is in the wrong layer. In the lab, the disk name `vda` in the layout is such a detail. A product would move it to a variable that the machine sets, as [Chapter 21](../part-04-layers-distro-machine-image/21-wic-storage-layout.md) shows.

## 41.3 Custom application, service, and SDK

The application writes a status record at a fixed interval. The code is short. The contract between the application and the system is what matters:

- It runs as its own user, created by the recipe with `useradd`.
- It writes in one directory of the data partition, and nowhere else.
- It replaces its file with `rename()`, so a reader or a power cut never finds half a record.
- It tells systemd when it is ready, and then pings the watchdog **after a successful write**.

```ini
# Extract of acme-telemetry.service
[Unit]
RequiresMountsFor=/data

[Service]
Type=notify
ExecStart=/usr/bin/acme-telemetry /data/telemetry
User=acme-telemetry
WatchdogSec=30
Restart=on-failure
ProtectSystem=strict
ReadWritePaths=/data/telemetry
CapabilityBoundingSet=
SystemCallFilter=@system-service
```

A `tmpfiles.d` file creates `/data/telemetry` with the right owner at each boot, so no command of the service runs as root.

A watchdog that is pinged by a timer thread proves that the timer thread runs. Ping it from the path that does the work.

The recipe compiles the program with `pkg-config`, installs the units through the `systemd` class, and creates the user. The build uses the directory variables for paths, and a `sed` command replaces them in the unit files. The layer therefore still works with a distro that changes `bindir`.

The application team does not need this layer to write code. They receive the SDK of the development image, built by CI for each platform release:

```bash
# In the build directory
bitbake -c populate_sdk acme-gateway-image-dev
```

The SDK version equals the platform release, and the application's CI states which one it uses. When the application becomes part of the product, its recipe points to the application repository with a fixed `SRCREV`, and the platform team reviews the update like any other change.

## 41.4 A/B storage layout, signed updates, and rollback

| Partition | Content | Written by |
|---|---|---|
| `boot` | Slot selection script and U-Boot environment, two copies | U-Boot, RAUC |
| `rootfs_a`, `rootfs_b` | Kernel and root file system | Factory, then RAUC |
| `data` | Application state and RAUC status | Application, RAUC |

Three programs share the decision to keep an update:

1. **U-Boot** counts. It decrements the counter of a slot and saves it **before** it starts the kernel. A kernel that hangs still costs an attempt.
2. **The health check** judges. It runs before `boot-complete.target` and tests what the customer pays for: the data partition is mounted, the service is active, and its last record is recent. If it fails, the system reboots.
3. **RAUC** confirms. Its mark-good service depends on `boot-complete.target`. It resets the counter only if the health check passed.

Remove any one of them, and a class of failures is no longer covered. A product without a health check, for example, keeps an update that boots perfectly and does nothing useful.

A subtle trap is the difference between the two ways to install a slot. The factory writes a disk image, and the field writes a bundle. Both must contain the same root file system, bit for bit. If the `wic` layout declares mount points, `wic` edits `/etc/fstab` in the disk image only, and the first update silently removes the mount of `/data`. The gateway layer avoids it:

- The image recipe writes `fstab`, with partition labels that are valid for both slots.
- The layout copies the finished ext4 file into both slots with the `rawcopy` source.

```text
part --source rawcopy --ondisk vda --sourceparams="file=${IMGDEPLOYDIR}/${IMAGE_LINK_NAME}.ext4" --part-name rootfs_a ...
```

The signing key is not in any layer. `RAUC_KEY_FILE` points to a file outside the repository for development. In production, it holds a PKCS#11 URI, and only the release job can reach the HSM. The device only has the certificate of the CA, so signing certificates can be replaced without touching the fleet.

> **Note:** Signed bundles protect the update path. They do not protect against somebody who writes to the eMMC directly. That needs verified boot, from [Chapter 36](../part-08-security-compliance/36-verified-boot.md). Decide this before the first board is produced, because fuses and boot firmware cannot always be changed later.

## 41.5 CI pipeline, automated tests, SBOM, and CVE report

The pipeline of [Chapter 31](../part-07-quality-ci/31-continuous-integration.md) runs on each merge request. A release adds a signature, evidence, and a person who approves:

```mermaid
sequenceDiagram
    actor M as Release manager
    participant G as Git
    participant C as CI
    participant H as HSM
    participant T as Test bench
    participant A as Release archive
    participant U as Update server
    M->>G: Tag 1.2.0 on the release branch
    G->>C: Start the release job
    C->>C: Build with pinned revisions
    C->>H: Sign the bundle
    H-->>C: Signature
    C->>T: Install 1.1.0, update to 1.2.0, run the tests
    T-->>C: Report
    C->>T: Install a broken bundle
    T-->>C: Rollback confirmed
    C->>A: Store images, SBOM, CVE report, revisions, sources
    C-->>M: Ask for approval
    M->>U: Publish to 1 % of the fleet, then to all
```

*Figure D41.2. Release process.*

The acceptance tests are an OEQA module in the product layer, so they are versioned with the product. They test requirements, not implementation details:

```python
@OETestDepends(['acme_gateway.AcmeGatewayTest.test_health_check'])
def test_telemetry_record(self):
    record = json.loads(self.check('cat /data/telemetry/status.json'))
    self.assertGreater(record['uptime'], 0)
```

Always test the update **from the versions that are in the field**, not only a fresh installation. The new version may be perfect while the old one cannot install it, for example because the bundle needs a format that the old client does not know.

For each release, the archive receives:

| File | Produced by | Answers the question |
|---|---|---|
| Disk image and block map | `wic` | What does the factory write? |
| Update bundle | `bundle` class of `meta-rauc` | What does the fleet install? |
| Package manifest | Image recipe | Which packages and versions? |
| SPDX document | `create-spdx` | Which sources and licenses? |
| CVE report | `sbom-cve-check` | Which known vulnerabilities, and what was decided? |
| Layer revisions and configuration | CI | How do we rebuild it? |
| Source archives | Copy of `DL_DIR` | Can we rebuild it when upstream is gone? |
| Test report | `testimage` | What was verified? |

The CVE report of the release is a photograph. New vulnerabilities appear the next day, so CI repeats the analysis on the stored SBOM of every supported release, without a new build.

## 41.6 Release checklist and design review

Automate the checks that a machine can do. The lab has a script, `release-check.sh`, that collects the files and refuses a development version number, an SSH server in the production image, or a layer with uncommitted changes. Keep the remaining questions for people:

| Topic | Question |
|---|---|
| Requirements | Does each one have a test or a named person who accepts the gap? |
| Updates | Was the update tested from each version in the field? Was a rollback shown? |
| Keys | Who can sign? What happens if the key leaks, or if that person leaves? |
| Vulnerabilities | Does each ignored CVE have a reason that is still true? |
| Licenses | Can we deliver the corresponding sources today, on request? |
| Capacity | How much of a slot is free? Is it enough for ten years of growth? |
| Maintenance | On which date does the LTS support end, and who has the budget to migrate? |
| Recovery | What does a technician do when both slots are broken? |

The slot size deserves attention: it is the one number in the project that cannot be changed easily in the field. The gateway uses slots of 512 MB for an image that is much smaller.

A design review works when the reviewers did not build the product. Give them the requirements and the archive of the release, not the source tree. If they cannot find an answer in it, neither will the colleague who handles an incident in five years. The complete lists are in [Appendix F](../appendices/f-checklists.md).

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `/data` is not mounted after the first update | Mount point declared in the `.wks` file only | Write `fstab` in the image recipe |
| Company appends are ignored in the product | `DISTROOVERRIDES` does not contain the parent distro | Set it in the distro file, check with `bitbake-getvar OVERRIDES` |
| Every update rolls back | The health check starts before the service wrote its first record | Order the units, and use `Type=notify` |
| The service fails, although it works on a workstation | The unit calls a command that is not in the image. BusyBox in OE-Core has no `install`, for example | Test on the target, and use `tmpfiles.d` or `StateDirectory=` |
| QEMU stops at the U-Boot prompt | `runqemu` attaches the disk as SCSI by default | `QB_DRIVE_TYPE = "/dev/vd"` |
| A unit fails in some boots only | On a read-only root, it starts before `/var/lib` is writable | Add `After=var-volatile-lib.service` |
| No update ever rolls back | Mark-good does not depend on the health check | Check the dependencies of `boot-complete.target` |
| The bundle is refused: compatible mismatch | `RAUC_BUNDLE_COMPATIBLE` differs from `system.conf` | Use one naming rule for both, with the machine name |
| The release cannot be rebuilt | Floating branches in the setup, or missing source archives | Pin revisions, and test an old rebuild once a year |

## Summary

- Requirements select the architecture: write down which one justifies each part.
- Upstream, board, company, and product layers have different owners and different rhythms.
- A rollback needs three parts: a counter in the bootloader, a judgment by the health check, and a confirmation by the update client.
- The factory image and the update bundle must install the same bits.
- A release is a set of evidence. The binary is only one file in it.

Build it in [Lab 19](../../labs/lab-19-capstone/README.md).

## Review questions

1. Why does U-Boot save the attempt counter before it starts the kernel?
2. The health check only tests that the system reached `multi-user.target`. Which failure does it miss?
3. A second product line needs the same update mechanism. Which files move, and to which layer?
4. Why must the signing certificate be different from the CA certificate that is stored on the device?
5. A critical CVE is published in a library of release 1.0.0. List the steps up to the fielded fix, with the file of the archive that each step uses.
