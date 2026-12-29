# Chapter 36. Verified boot and data protection

Verified boot makes sure that a device only runs software that you signed. Encryption protects the data when somebody has the storage in hand. Both depend on keys, and the keys need more care than the code.

## Objectives

After this chapter, you can:

- Describe a chain of trust, and find the first gap in it.
- Sign a FIT image with OE-Core, and put the public key in U-Boot.
- Protect a root file system with `dm-verity`, and store the root hash in a trusted place.
- Choose where an encryption key lives, and what releases it.
- Organize development keys, production keys, and their rotation.

## 36.1 Chain of trust from ROM fuses to the root filesystem

The chain starts with something that nobody can change: the boot ROM and a hash in fuses. Each stage then verifies the next one before it gives control.

![Chain of trust from the boot ROM to the root filesystem](../../illustrations/i36.1-chain-of-trust.svg)

*Figure I36.1. Chain of trust.*

| Link | Verified by | Where the reference is |
|---|---|---|
| First bootloader (SPL or TF-A) | Boot ROM | Hash of the public key, in fuses |
| U-Boot, TF-A, and OP-TEE | SPL or TF-A | Public key in the SPL device tree, or certificates |
| Kernel, device tree, initramfs | U-Boot | Public key in the U-Boot device tree |
| Root file system | Kernel, with `dm-verity` | Root hash in the signed initramfs or command line |
| Applications and data | `dm-verity`, or IMA for writable files | Same as above |

The first link depends on the SoC. Its tools and formats come from the vendor: HAB or AHAB on NXP i.MX, secure boot on STM32MP and TI K3, for example. The rest is common.

```mermaid
sequenceDiagram
    participant ROM as Boot ROM
    participant SPL as SPL
    participant UB as U-Boot
    participant K as Kernel
    participant FS as Root file system
    ROM->>SPL: Check with fused hash
    SPL->>UB: Check with key 2
    UB->>K: Check FIT with key 3
    alt Signature valid
        UB->>K: Start
        K->>FS: Open dm-verity with root hash
        K->>FS: Read a block
        FS-->>K: Data and hashes
        K->>K: Hash wrong: I/O error
    else Signature invalid
        UB->>UB: Refuse, other slot or stop
    end
```

*Figure D36.1. Verified boot.*

Verified boot answers "is this software from us?" It does not answer:

- **Is it recent?** An old signed release with a known hole is still valid. Rollback protection needs a counter in fuses, RPMB, or a TPM.
- **Is it running correctly?** A flaw in a signed program can be exploited.
- **What happened during the boot?** This is measured boot: each stage records hashes in a TPM, and a server or a sealed key checks them later.

The device itself has a life cycle. The fuses that enable the checks are written once:

```mermaid
stateDiagram-v2
    [*] --> Blank : chip delivered
    Blank --> Development : development keys
    Blank --> Provisioned : key hash fused in the factory
    Provisioned --> Locked : secure boot enforced, JTAG closed
    Locked --> Fielded : shipped
    Fielded --> Fielded : signed update
    Fielded --> Return : back for analysis
    Return --> Fielded : repaired, secrets renewed
    Return --> Retired
    Fielded --> Retired : secrets erased
    Development --> [*] : never shipped
    Retired --> [*]
```

*Figure D36.2. Device security life cycle.*

> **Warning:** Closing a device cannot be undone. A wrong hash in the fuses destroys the board. Test the complete procedure with development keys on boards that you can lose, then with production keys on a few units.

## 36.2 Signed U-Boot and FIT images; UEFI Secure Boot

A **FIT image** packs a kernel, device trees, and an initramfs in one file. A **configuration** selects one of each, and the signature covers the configuration. OE-Core generates it with `linux-yocto-fitimage`, or with your own recipe that inherits `kernel-fit-image`:

```bitbake
# conf/machine/acme-gateway.conf or a distro include file

# Public key: goes into the U-Boot device tree. Private key: signs the FIT image.
UBOOT_SIGN_ENABLE = "1"
UBOOT_SIGN_KEYDIR = "${ACME_KEYDIR}"
UBOOT_SIGN_KEYNAME = "acme-dev"        # acme-dev.key and acme-dev.crt
FIT_HASH_ALG = "sha256"
FIT_SIGN_ALG = "rsa2048"

# The kernel recipe deploys the files that the FIT recipe needs
KERNEL_CLASSES += "kernel-fit-extra-artifacts"

# The initramfs is a part of the signed configuration
INITRAMFS_IMAGE = "acme-initramfs"
```

> **Legacy LTS (5.0):** The class is `kernel-fitimage`, and the FIT image is an extra `KERNEL_IMAGETYPE` of the kernel recipe. Later releases replaced it by a separate recipe, so the FIT image no longer forces the kernel to build again when the initramfs changes.

The build adds the public key to `u-boot.dtb` with the property `required = "conf"`. U-Boot then refuses a configuration without a valid signature from this key.

Four settings decide if the signature is worth something:

| Setting | Why |
|---|---|
| `FIT_SIGN_INDIVIDUAL = "0"` (default) | Signing the images instead of the configuration lets an attacker combine an old kernel with another device tree |
| `# CONFIG_LEGACY_IMAGE_FORMAT is not set` | The old `uImage` format has no signature |
| `CONFIG_ENV_IS_NOWHERE=y`, or an environment with a list of allowed variables | A writable `bootcmd` or `bootargs` bypasses the check |
| `CONFIG_BOOTDELAY=-2` | No prompt for a person with a serial cable |

To protect U-Boot itself, `UBOOT_FITIMAGE_ENABLE` puts it in a FIT image, and `SPL_SIGN_ENABLE` signs this image for the SPL. TF-A platforms can use its trusted board boot instead. The SPL is signed with the tool of the SoC vendor, in a deploy task of your BSP layer.

**UEFI.** On x86 and some Arm boards, the firmware verifies EFI programs with the keys PK, KEK, and `db`. The `uki` class builds a unified kernel image: one EFI file with the kernel, the initramfs, and the command line. With `UKI_SB_KEY` and `UKI_SB_CERT`, the class signs it. The signing tool comes from another layer, `meta-secure-core`, and `systemd-boot` must be signed too. `meta-arm` has a machine to try it: `qemuarm64-secureboot`.

> **Warning:** A kernel command line outside the signed part is a hole. With `init=/bin/sh`, or another `root=`, a valid kernel starts any software. Put the arguments in the U-Boot binary, in the signed device tree, or in the UKI.

## 36.3 `dm-verity` for the root filesystem

A signature on a root file system would need a complete read at each boot. `dm-verity` uses a hash tree: a hash for each block, hashes of these hashes, and one **root hash** on top. The kernel checks each block when it is read. Only the root hash needs protection, and it is 32 bytes long.

OE-Core has no class for this. The layer `meta-security` provides `dm-verity-img` and an initramfs:

```bitbake
# conf/distro/acme.conf
# "security" also makes meta-security enable CONFIG_DM_VERITY in linux-yocto
DISTRO_FEATURES:append = " security"

IMAGE_CLASSES += "dm-verity-img"
DM_VERITY_IMAGE = "acme-image"
DM_VERITY_IMAGE_TYPE = "ext4"

# This initramfs contains the root hash, and opens the device with veritysetup
INITRAMFS_IMAGE = "dm-verity-image-initramfs"
```

The build order matters, because each file contains a hash of the previous one:

1. `do_image_ext4` creates the file system.
2. The class adds the hash tree at the end (`.ext4.verity`), and writes the root hash in an `.env` file.
3. The initramfs copies this file.
4. The FIT recipe packs the initramfs and signs the configuration.
5. `do_image_wic` assembles the disk from the FIT image and the `.verity` file.

> **Warning:** A signed initramfs that does not run protects nothing. If the kernel can resolve `root=` itself, a boot without the initramfs mounts the partition directly and shows no error. Make this case fail, and test on the target that `/` is on `/dev/mapper/`.

A new root file system therefore always needs a new FIT image. In an A/B scheme, both belong to the same slot.

Consequences for the product:

- The root file system is strictly read-only. Even a mount that replays the ext4 journal changes a block. Use `read-only-rootfs`, and put state on another partition ([Chapter 21](../part-04-layers-distro-machine-image/21-wic-storage-layout.md)).
- A flash error looks like an attack: the read returns an I/O error. Decide what the device does, for example a reboot to the other slot, with the option `panic_on_corruption` or `restart_on_corruption` of the kernel target.
- The cost is one hash calculation for each block on the first read. It is small with crypto instructions. Measure the boot time on your SoC.

Other tools fit other needs. **IMA/EVM** (`meta-integrity`) checks single files, and works on a writable file system. **fs-verity** protects single read-only files. **SquashFS or EROFS** with `dm-verity` gives a smaller image than ext4.

[Lab 16](../../labs/lab-16-signed-fit-verity/README.md) builds this chain in QEMU, then attacks it.

## 36.4 Storage encryption with TPM or OP-TEE key sealing

Integrity does not hide anything. If the data partition contains customer data or credentials, encrypt it with `dm-crypt` and LUKS2, or with `fscrypt` for single directories.

Encryption is easy. The difficult question is where the key is, because the device must unlock without a person:

| Key location | Protects against | Does not protect against |
|---|---|---|
| File on the same storage | Nothing | Everything |
| Derived from a serial number | Casual reading | Anybody who reads your code |
| Sealed by a TPM 2.0, bound to PCR values | A stolen disk, and another software on the same board | Flaws in the trusted software. Bus probing of a discrete TPM without session encryption |
| Protected by OP-TEE with the hardware unique key | A stolen disk, and the normal world reading the key directly | A TEE that accepts requests from any software |
| Crypto engine of the SoC (CAAM, for example) | The same as OP-TEE | Depends on the SoC state: works only when closed |

With a TPM, the key is **sealed**: the TPM releases it only if its PCRs contain the expected measurements. On systemd systems, `systemd-cryptenroll` does the enrollment:

```bash
# At first boot, from the initramfs or a provisioning service
cryptsetup luksFormat --type luks2 /dev/disk/by-partlabel/data /run/initial.key
systemd-cryptenroll --unlock-key-file=/run/initial.key \
    --tpm2-device=auto --tpm2-pcrs=7 /dev/disk/by-partlabel/data
# Remove the initial key: only the TPM can unlock the partition now
systemd-cryptenroll --unlock-key-file=/run/initial.key \
    --wipe-slot=password /dev/disk/by-partlabel/data
```

In OE-Core, this needs `PACKAGECONFIG:append:pn-systemd = " cryptsetup tpm2"`, with `meta-oe` for `cryptsetup` and `meta-security/meta-tpm` for the TPM libraries.

Three points need a decision early:

- **PCR selection.** A PCR that measures the kernel changes at each update, and the data becomes unreadable. PCR 7 records the UEFI Secure Boot state, so it is stable, but it only means something with UEFI. For U-Boot, `CONFIG_MEASURED_BOOT` measures the images: plan a signed policy, or a new seal before the reboot.
- **No TPM.** The kernel can use OP-TEE as the back end of its *trusted keys* (`CONFIG_TRUSTED_KEYS_TEE`). The key never leaves the kernel, and only a protected copy is on the disk.
- **Order.** Encryption without verified boot is weak: an attacker replaces the software and lets the device unlock its own data.

Per-device secrets, such as a TLS client key, are better generated inside the TPM or the TEE and never exported. The factory then only signs a certificate request.

## 36.5 Key management: HSMs, development keys, production keys, and rotation

If a signing key leaks, an attacker can sign software for all the devices in the field. If a key is lost, you can never update them again.

| | Development keys | Production keys |
|---|---|---|
| Created by | A script, on each workstation or CI runner | A ceremony with two people, in an HSM |
| Stored in | A local directory, never in Git | An HSM or a key management service, with a tested backup |
| Used by | Every developer | The release job only, after an approval |
| Accepted by | Development boards | Shipped devices |

Never let a production device accept a development key. Never put a private key in a layer. The usual accidents are a `keys/` directory added "for now", and a key copied to `tmp/` or to a CI artifact.

**Sign outside the build, or through an interface.** The build can call an HSM with PKCS#11. `mkimage` accepts an OpenSSL engine with `-N`, and `FIT_MKIMAGE_EXTRA_OPTS` and `UBOOT_MKIMAGE_SIGN_ARGS` pass options to it. RAUC accepts `pkcs11:` URIs for its keys. The alternative is a separate job: BitBake produces an unsigned image, and a small signing service with its own access rules signs it. This second way keeps the credentials out of the build containers.

**Plan the rotation before the first device ships:**

- Fuse the hashes of several keys if the SoC allows it (many have four), and use the first one. You can revoke it later.
- Keep one key per role: bootloader, kernel, update bundles, and modules. A leak then has a limited effect.
- For updates, use a certificate authority in the device keyring, and a short-lived signing certificate. The signer can change without a change on the devices.
- To replace a key, ship an intermediate release that is signed by the old key and trusts both. Remove the old key only when all the devices have this release.

Certificates expire, and devices without a correct clock see any date. Test an update on a device that starts in 1970, and on one that was in a box for three years.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| U-Boot starts a FIT image without a signature | The key is not in the device tree that U-Boot really uses | Print the `/signature` node in U-Boot with `fdt print`. Look for `required` |
| `Verification failed` after a key change | U-Boot and FIT image are from different builds | Deploy both, and check that `UBOOT_SIGN_KEYNAME` is the same |
| The FIT recipe does not find `linux.bin` | `kernel-fit-extra-artifacts` is missing | Add it to `KERNEL_CLASSES` |
| `dm-verity` reports corruption on a new image | The partition was mounted read-write, or the root hash is from another build | Mount read-only, and update the FIT image and root file system together |
| All signatures are correct, but `/` is not a device mapper node | The boot command skips the initramfs, for example `bootm <fit> - <fdt>` | Pass the FIT address as the ramdisk argument. Use a `root=` value that only the initramfs can resolve |
| The data partition no longer unlocks after an update | The key is sealed to PCRs that changed | Choose stable PCRs, or seal again before the reboot |
| Development boards refuse the release | They trust another key | Expected. Use a build signed with the development key |

## Summary

- A chain of trust is as strong as its first gap. Consoles and environments are frequent gaps.
- The FIT signature covers a configuration: kernel, device tree, and initramfs together.
- `dm-verity` checks the root file system block by block. The root hash must be in a signed file.
- Encryption needs verified boot and a hardware-protected key.
- Production keys are in an HSM, have one role each, and have a rotation plan.

Practice with [Lab 16](../../labs/lab-16-signed-fit-verity/README.md).

## Review questions

1. All your images are signed, but the U-Boot console is open. What can an attacker with a serial cable do?
2. Why does the signature cover the FIT configuration and not each image?
3. The root hash is stored in a text file on the boot partition. What does `dm-verity` still protect against, and what not?
4. Why does a data partition sealed to a kernel measurement become unreadable after an update?
5. What does verified boot not do against an old, vulnerable, signed release?
6. Describe the steps to replace the key that signs updates for devices in the field.
