# Chapter 37. OTA updates

An update mechanism is the only way to correct a product after the sale. It must survive a power cut at any moment, refuse software that you did not sign, and return to the old version when the new one fails.

## Objectives

After this chapter, you can:

- Compare the update models, and choose one for your storage, network, and team.
- Compare RAUC, SWUpdate, Mender, and OSTree with criteria that matter for your product.
- Integrate an A/B update with a signed bundle, a bootloader handshake, and an automatic rollback.
- Decide when and how to update the bootloader.
- Move data between versions, and roll out an update to a fleet in stages.

## 37.1 Update models: A/B images, delta updates, file trees, containers, and packages

| Model | Principle | Strength | Limit |
|---|---|---|---|
| A/B images | Write a complete image to the inactive slot, then switch | Atomic, same content as tested, easy rollback | Twice the storage for the system |
| Recovery image | A small system writes the only main slot | Little storage | The device does not work during the update, and there is no rollback to the old version |
| Delta | Send only the blocks that changed | Less traffic | A complement to A/B, not a replacement. Depends on reproducible images |
| File tree | Content-addressed files and hard links, several versions side by side | Shares identical files | No block-level integrity without another mechanism |
| Containers | The base system is fixed, the applications are images | Applications have their own release rhythm | The base system still needs an update method |
| Packages | `opkg`, `dnf`, or `apt` on the target | Small downloads | Not atomic. The number of combinations in the field grows without limit |

For most devices, A/B images are the right base. You ship exactly what your tests ran on. Add delta transfer when the traffic is expensive, and containers when applications change faster than the system.

Avoid package updates in the field. A power cut in the middle of a transaction leaves a state that nobody tested. They are excellent for development ([Section 13.7](../part-03-recipes-packaging/13-packaging.md)).

## 37.2 RAUC, SWUpdate, Mender, and OSTree: comparison criteria

| Criterion | RAUC | SWUpdate | Mender | OSTree |
|---|---|---|---|---|
| Model | Slots, usually A/B | Free: handlers for images, files, and scripts | A/B, and update modules for applications | File trees |
| Artifact | Signed bundle | Signed `.swu` archive | Artifact, signature supported | Commits in a repository, GPG signatures |
| Delta | Adaptive update by blocks, streaming over HTTP | librsync, and delta handlers | Yes, check the product plan | Per file, and static deltas |
| Bootloader | U-Boot, barebox, GRUB, EFI, custom script | U-Boot, GRUB, EFI Boot Guard | U-Boot, GRUB | Several, through boot entries |
| Server | None included. hawkBit through a separate client, or your own | hawkBit client included, local web interface | Own server, hosted or self-hosted | HTTP server. Fleet logic from another project |
| Yocto layer | `meta-rauc` | `meta-swupdate` | `meta-mender` | `meta-updater` (with Uptane) |
| License | LGPL-2.1 | GPL-2.0 with an OpenSSL exception | See the repository of each component | See the repository |

All four layers have a `wrynose` branch. Features and plans change, so verify the row that decides your choice in the current documentation.

Questions that separate them better than a list of functions:

1. **Do you need a server, or do you have one?** If you want a complete service, start with Mender. If a backend already exists, an agent with an API such as RAUC or SWUpdate is easier to integrate.
2. **How unusual is the hardware?** Several processors, FPGAs, or raw NAND: SWUpdate has handlers for many of them.
3. **Is one strict model enough?** RAUC does less by design, with a declarative configuration. There is less to misuse.
4. **Is the boot verified with `dm-verity`?** Then the block image must be identical on the device. A/B image tools fit naturally.
5. **Who maintains the integration?** Look at the activity of the project and the layer, not only at today's functions.

The rest of the chapter uses RAUC. The concepts are the same in the other tools.

## 37.3 Integration: bundles, signatures, bootloader handshake, and rollback

Five elements must agree: the partition layout, the system configuration, the bootloader script, the health check, and the bundle.

**System configuration**, installed by `rauc-conf`. In the `wrynose` branch, `meta-rauc` puts it in `/usr/lib/rauc/system.conf`:

```ini
[system]
# A bundle for another product is refused, even with a valid signature
compatible=acme-gateway
bootloader=uboot
bundle-formats=verity
data-directory=/data/rauc

[keyring]
path=ca.cert.pem

[slot.rootfs.0]
device=/dev/disk/by-partlabel/rootfs-a
type=ext4
bootname=A

[slot.rootfs.1]
device=/dev/disk/by-partlabel/rootfs-b
type=ext4
bootname=B
```

**Bundle**, built by a recipe with the `bundle` class:

```bitbake
SUMMARY = "Acme gateway update"
LICENSE = "MIT"

inherit bundle

RAUC_BUNDLE_COMPATIBLE = "acme-gateway"
RAUC_BUNDLE_VERSION = "${DISTRO_VERSION}"
RAUC_BUNDLE_FORMAT = "verity"

RAUC_BUNDLE_SLOTS = "rootfs"
RAUC_SLOT_rootfs = "acme-image"
RAUC_SLOT_rootfs[fstype] = "ext4"
# Lets the device reuse blocks that it already has
RAUC_SLOT_rootfs[adaptive] = "block-hash-index"

# Paths, or pkcs11: URIs. Set by the release job, not in the layer.
RAUC_KEY_FILE ?= "${ACME_KEYDIR}/signing.key.pem"
RAUC_CERT_FILE ?= "${ACME_KEYDIR}/signing.cert.pem"
```

In the `verity` format, the signature covers a manifest with a root hash, and the kernel checks each block of the bundle when RAUC reads it. This is why RAUC needs `DM_VERITY`, SquashFS, and loop devices in the kernel. `meta-rauc` adds them to `linux-yocto` when `rauc` is in `DISTRO_FEATURES`. With another kernel, you add them.

**Bootloader handshake.** RAUC and U-Boot share three variables in the U-Boot environment: `BOOT_ORDER`, `BOOT_A_LEFT`, and `BOOT_B_LEFT`. U-Boot takes the first slot in the order that has attempts left, and decrements its counter **before** it starts the kernel:

```mermaid
sequenceDiagram
    participant R as RAUC in slot A
    participant E as U-Boot environment
    participant U as U-Boot
    participant B as System in slot B
    R->>R: Check signature and compatible
    R->>E: Mark slot B as bad
    R->>R: Write the image to slot B
    R->>E: BOOT_ORDER = B A, BOOT_B_LEFT = 3
    R->>U: Reboot
    U->>E: BOOT_B_LEFT = 2
    U->>B: Start slot B
    alt Health check passes
        B->>E: mark-good: BOOT_B_LEFT = 3
    else Hang, panic, or failed check
        B->>U: Reset by watchdog or reboot
        U->>E: BOOT_B_LEFT = 1, then 0
        U->>R: Counter is 0: start slot A
    end
```

*Figure D37.1. A/B update with rollback.*

A slot goes through these states:

```mermaid
stateDiagram-v2
    [*] --> Good : factory image
    Good --> Bad : installation starts
    Bad --> Trying : image written and verified
    Bad --> Bad : installation interrupted
    Trying --> Good : mark-good after the health check
    Trying --> Trying : failed boot, attempts left
    Trying --> Exhausted : no attempt left
    Exhausted --> Bad : new installation starts
```

*Figure D37.2. Slot status.*

**Rollback** works only if three things reset or report the device:

- A **hardware watchdog**, started by the bootloader and served by systemd (`RuntimeWatchdogSec=`). It covers a kernel that hangs.
- `panic=5` on the kernel command line, so that a panic reboots.
- A **health check** that decides on `mark-good`. RAUC installs `rauc-mark-good.service`, which runs after `boot-complete.target`. Order your own check before this target.

```ini
# acme-health.service
[Unit]
Description=Decide if this boot is good
Before=boot-complete.target
After=network-online.target acme-gatewayd.service
FailureAction=reboot

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/libexec/acme-health

[Install]
RequiredBy=boot-complete.target
```

What to test in the check is a product decision. The most important test is: **can this version install the next update?** A device that has lost its network driver but marks itself good is lost.

> **Warning:** Do not require an external server in the health check. When your server is down, the whole fleet would roll back. Check that the network stack works, and treat the server as optional.

Verified boot and updates must agree too. With `dm-verity`, the bundle contains the `.verity` image and the FIT image of the same build. A slot is then a pair, or the FIT image is in the slot.

## 37.4 Updating boot firmware safely

The bootloader has no older stage that could fall back to a copy, except the boot ROM. A failed write can destroy the device. So ask first if the update is necessary: often it is not. A security hole in the verification code is a good reason.

Safe methods use a hardware function that switches between two copies:

| Storage | Method | In RAUC |
|---|---|---|
| eMMC | Two hardware boot partitions. Write the inactive one, then switch it in `EXT_CSD` | Slot type `boot-emmc` |
| SD card or eMMC user area, ROM reads the MBR | Two regions. The new MBR points to the other one, in one 512-byte write | `boot-mbr-switch` |
| Same, ROM reads the GPT | Two regions, switched in the partition table | `boot-gpt-switch` |
| Boot ROM with a fallback offset | Two copies at addresses that the ROM knows | `boot-raw-fallback` |
| One location only | None is safe | Do not update in the field |

Rules for this update:

- Install it only when the version is different, and keep it separate from normal releases.
- Do not store the environment in the bootloader partition: the update would delete the state of the slots.
- The new bootloader must start the old system, because a rollback of the system does not roll back the bootloader.
- With secure boot, the new file must be signed for the fuses of every hardware revision.
- Test with real power cuts, hundreds of times, with a relay.

## 37.5 Data migration and fleet rollout

**Data.** The system is replaced, but the data partition stays. Four rules avoid most problems:

1. Keep only state on the data partition, never a copy of the default configuration.
2. Put a version number in the data format.
3. Migrate at the first start of the application, in one transaction: write the new file, `fsync`, then rename.
4. Keep the data readable for the previous version, or make a copy before the migration. After a rollback, the **old** application meets the **new** data. This case is rarely tested.

**Downgrades.** An old signed bundle is still valid. In RAUC, `min-bundle-version` in `system.conf` refuses bundles below a version. It protects the update path. An attacker with write access to the storage needs a hardware counter as an obstacle ([Section 36.1](36-verified-boot.md#361-chain-of-trust-from-rom-fuses-to-the-root-filesystem)).

**Rollout.** Never send a release to the whole fleet at the same time:

| Stage | Share of the fleet | Go to the next stage when |
|---|---|---|
| Internal | Your own devices | All tests pass, including the update from each supported version |
| Canary | About 1% | No increase of rollbacks, resets, or errors for some days |
| Early | About 10%, in all regions and hardware revisions | The same |
| General | All | |

Prepare the device side:

- Add a random delay to the polling interval. Otherwise the devices arrive together after a power failure in a city.
- Report the version, the slot, and the result of the last installation. Without this data, you cannot see a rollback.
- Install in a window that the user accepts, and only with enough battery.
- Stop the rollout automatically if the rollback rate exceeds a limit.

Keep the update path tested from the **oldest** version in the field, not only from the last one. If a release cannot be skipped, declare it as mandatory in the server.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `rauc install` refuses the bundle: `compatible mismatch` | The bundle is for another product | Check `RAUC_BUNDLE_COMPATIBLE` and `system.conf` |
| Signature verification fails on new devices only | Wrong system date: the certificate is not valid yet | Set the clock before, or use `use-bundle-signing-time` |
| `fw_printenv` prints `Cannot initialize environment` on a new device, and RAUC shows every slot as bad | The environment is redundant, and the first `saveenv` wrote only one of the two copies | Save twice on the first boot, or create both copies in the factory |
| The device always starts the old slot | U-Boot and Linux do not use the same environment: other offset or size | Compare `fw_env.config` with the U-Boot configuration |
| The device never rolls back | Something marks the boot good too early, or there is no watchdog | Order the health check before `boot-complete.target` |
| The device returns to the old slot after some reboots | `mark-good` never runs, so the counter reaches 0 | Look at `rauc-mark-good.service` and its dependencies |
| Mounting the bundle fails | `DM_VERITY`, SquashFS, or loop support is missing | Check the kernel configuration |
| After a rollback, the application does not start | It cannot read the migrated data | Keep a copy, or keep the format compatible |

## Summary

- A/B images are atomic and testable. Deltas and containers add to them.
- Choose the tool by the server, the hardware, and the maintenance, and not by the number of features.
- The bootloader decrements a counter before each boot. Only a passed health check restores it.
- Update the bootloader rarely, and only with a hardware switch between two copies.
- Test the rollback with migrated data, and roll out in stages with a limit that stops everything.

Practice with [Lab 17](../../labs/lab-17-ab-update/README.md).

## Review questions

1. Why does U-Boot save the decremented counter before it starts the kernel, and not after?
2. The new version boots, but its network driver fails. Which element must detect this, and what happens next?
3. Why is a package manager a poor choice for updates in the field?
4. Your SoC reads the bootloader from a single fixed offset. What do you do about bootloader updates?
5. An update migrates a database, then the device rolls back. What can fail, and how do you prevent it?
6. What does `min-bundle-version` protect against, and what does it not protect against?
