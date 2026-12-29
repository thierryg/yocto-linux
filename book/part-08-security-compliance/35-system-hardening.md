# Chapter 35. System hardening

Hardening removes what an attacker can use: open interfaces, default credentials, excess privileges, and easy exploits. Most of it is configuration that belongs in the distro and image, where it applies to every product.

## Objectives

After this chapter, you can:

- Check that the binaries of an image have the expected compiler protections.
- Build a production image that differs from the development image by policy, not by hand.
- Give each device its own credentials and SSH host keys.
- Reduce the privileges of a service with systemd, and decide if you need SELinux or AppArmor.
- Select kernel options and sign modules.

## 35.1 Compiler and linker flags with `security_flags.inc`

`conf/distro/include/security_flags.inc` adds protections to all target code:

| Flag | Protection |
|---|---|
| `-fstack-protector-strong` | Detects a stack overflow before the function returns |
| `-D_FORTIFY_SOURCE=2` | Checks the size of buffers in common C library calls. Needs optimization |
| `-Wformat -Wformat-security -Werror=format-security` | Refuses unsafe format strings at compile time |
| `--enable-default-pie` in GCC | Position-independent executables, for address randomization |
| `-Wl,-z,relro,-z,now` | Makes the relocation tables read-only |

In 6.0, `defaultsetup.conf` includes this file. Every distro has it, including `nodistro`.

> **Legacy LTS (5.0):** Only `poky` includes the file. A custom distro must add `require conf/distro/include/security_flags.inc`. Look for this line when you migrate, because it is now redundant.

The flags are variables, so that a recipe with a problem can change one of them:

```bitbake
# conf/distro/acme.conf
# This recipe has its own start-up code. Reported upstream as issue 1234.
SECURITY_STACK_PROTECTOR:pn-acme-bootstub = ""
```

An exception for one recipe is better than a weaker default for all. Each one needs a comment.

A flag in a variable does not prove anything about the binary. A makefile that overwrites `CFLAGS` drops it, and prebuilt binaries never had it. Check the result:

```bash
# On the host, with binutils
readelf -W -h -l -d usr/bin/training-hello | grep -E 'Type:|GNU_RELRO|GNU_STACK|FLAGS'
```

Expect the type `DYN`, a `GNU_RELRO` segment, a `GNU_STACK` segment without `E`, and the flag `NOW`. The QA check `ldflags` finds many recipes that ignore `LDFLAGS`.

## 35.2 Removing development features from production images

An attacker looks at everything that a device exposes:

```mermaid
flowchart LR
    subgraph REM["Remote"]
        N["Network services"]
        W["Web interface"]
        U["Update channel"]
        R["Radio: Wi-Fi, Bluetooth"]
    end
    subgraph LOC["Physical access"]
        S["Serial console"]
        J["JTAG and boot mode pins"]
        B["USB and SD card"]
        F["Flash content"]
    end
    subgraph DEV["Device"]
        A["Applications"]
        K["Kernel and drivers"]
        L["Bootloader"]
        D["Keys and user data"]
    end
    N --> A
    W --> A
    R --> K
    U --> A
    B --> K
    S --> L
    J --> L
    F --> D
    A --> K
    K --> D
```

*Figure D35.1. Attack surface of an embedded device.*

Keep one common description and two images:

```bitbake
# recipes-core/images/acme-image.bb: what the customer receives
SUMMARY = "Acme gateway, production image"
LICENSE = "MIT"

inherit core-image

IMAGE_INSTALL = "packagegroup-core-boot packagegroup-acme-gateway"
IMAGE_FEATURES += "read-only-rootfs"

# Stop the build if a development feature arrives from local.conf or a layer.
python () {
    banned = {"allow-empty-password", "empty-root-password", "allow-root-login",
              "serial-autologin-root", "tools-debug", "tools-sdk", "dbg-pkgs"}
    found = banned & set((d.getVar("IMAGE_FEATURES") or "").split())
    if found and d.getVar("PN") == "acme-image":
        raise bb.parse.SkipRecipe("not allowed in production: " + " ".join(sorted(found)))
}
```

```bitbake
# recipes-core/images/acme-image-dev.bb: the same, with tools
require acme-image.bb

SUMMARY = "Acme gateway, development image"

IMAGE_FEATURES += "ssh-server-openssh tools-debug allow-root-login"
```

> **Legacy LTS (5.0):** The image feature `debug-tweaks` groups the password and root login options. OE-Core removed it. Each option now has its own name, and the login banner warns when `root` has no password.

The guard above is important: `EXTRA_IMAGE_FEATURES` in a developer's `local.conf` changes production images as well. For the same reason, only CI builds releases, from a known configuration.

Other things that often stay by mistake:

- Test tools and compilers that come through a package group
- `package-management`, which is useless if you update complete images
- Debug files: symbols, source maps, and test certificates of an application
- Kernel interfaces such as `debugfs`, and `/proc/config.gz`

Compare the manifest of the production image with an approved list in CI. A new package must be a decision.

## 35.3 Credentials, SSH host keys, and serial console access

**Passwords.** A password that is the same on all devices is public after the first device is opened. Several regulations forbid it. Without the feature `empty-root-password`, OE-Core locks the `root` password. If an account needs one, set a hash, never the text:

```bitbake
# conf/distro/acme.conf or the image recipe
inherit extrausers

# Hash from: openssl passwd -6. Single quotes, and a backslash before each $
ACME_ADMIN_HASH = "\$6\$q0examplesalt\$replaceWithARealHash"
EXTRA_USERS_PARAMS = "useradd -p '${ACME_ADMIN_HASH}' -G sudo admin;"
```

Even so, all the devices share this password. Better options are a password generated at the factory and printed on the label, a first-use dialog that requires a new one, or only SSH keys or certificates.

**SSH host keys.** The key must be unique for each device, and stable. Two traps:

- A key in the image is the same everywhere, and anybody with the image can impersonate a device. Never install host keys from a recipe, except in a test image.
- With `read-only-rootfs`, OE-Core moves the OpenSSH keys to `/var/run/ssh`, in RAM. The device then has a new key after each boot, and users learn to ignore the warning of their client.

Store the keys on the persistent data partition, and generate them at first boot when the random generator is ready.

**Serial console.** The machine opens a login prompt on `SERIAL_CONSOLES`. A console with a login is a risk if a default password exists. A console of the **bootloader** is worse: `init=/bin/sh` on the kernel command line gives a root shell. For production, remove the prompt and lock U-Boot:

```bitbake
# In the machine configuration used for production
SERIAL_CONSOLES = ""
```

```text
# U-Boot fragment: no way to interrupt the boot
CONFIG_BOOTDELAY=-2
```

Plan how your own service team gets access. A signed, time-limited debug token is good. A secret password in all the devices is not.

## 35.4 Service sandboxing with systemd

A daemon rarely needs all the rights of `root`. systemd can remove most of them without a change in the code:

```ini
# acme-sensord.service
[Unit]
Description=Acme sensor daemon

[Service]
ExecStart=/usr/bin/acme-sensord

# A temporary user without a home or files
DynamicUser=yes
# Persistent data in /var/lib/acme-sensord, with the right owner
StateDirectory=acme-sensord

# File system: read-only, private /tmp, no user data
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes

# Only one device
DevicePolicy=closed
DeviceAllow=/dev/i2c-1 rw
SupplementaryGroups=i2c

# No new privileges, no capabilities, only IP and UNIX sockets
NoNewPrivileges=yes
CapabilityBoundingSet=
RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6
SystemCallFilter=@system-service
MemoryDenyWriteExecute=yes

[Install]
WantedBy=multi-user.target
```

Measure on the target with `systemd-analyze security acme-sensord.service`. It gives an exposure score and a list of the missing options. Use the score to compare two versions of a unit, not as a certificate.

Work in steps: add a few options, run the functional tests, and read the journal. `SystemCallFilter` ends the process with `SIGSYS` when it calls something else, so test the error paths too. `MemoryDenyWriteExecute` breaks programs with a just-in-time compiler.

The kernel must support the mechanisms, such as namespaces, cgroups, and seccomp. Otherwise systemd ignores some options, with only a message in the journal. Check this if your vendor kernel has a small configuration.

## 35.5 Mandatory access control: SELinux and AppArmor through `meta-selinux` and `meta-security`

Sandboxing protects the services that you configured. Mandatory access control (MAC) applies one policy to the whole system, and `root` cannot bypass it.

| | SELinux | AppArmor |
|---|---|---|
| Rules based on | Labels on files and processes | Paths of programs |
| Default for an unknown program | Depends on the policy, often confined | Not confined |
| Layer | `meta-selinux` | `meta-security` |
| `DISTRO_FEATURES` | `acl xattr pam selinux` | `security apparmor` |
| File system | Needs extended attributes | No special need |
| Effort | High: a policy for the complete system | Medium: a profile for each exposed service |

Both layers have a `wrynose` branch. `meta-selinux` provides several variants of the reference policy, selected with `PREFERRED_PROVIDER_virtual/refpolicy`. Its README says that the reference policies need to be tailored for your environment, and this is where the work is.

A realistic plan:

1. Start with systemd sandboxing for every service. It costs hours, not months.
2. Add AppArmor profiles for the two or three programs that read data from the network.
3. Choose SELinux when a requirement asks for a system-wide policy, and when you have a person to maintain it.

In both cases, run in the permissive or complain mode during tests, collect the denials, and correct the policy. Then **enforce it in production**. A system in permissive mode only writes logs.

## 35.6 Kernel hardening options and module signing

Put the options in a configuration fragment of your distro or BSP layer ([Chapter 24](../part-05-bsp-boot/24-linux-kernel.md)), so that they survive a kernel upgrade:

```kconfig
# hardening.cfg
# Randomize the kernel address, and keep code and data apart
CONFIG_RANDOMIZE_BASE=y
CONFIG_STRICT_KERNEL_RWX=y
CONFIG_STRICT_MODULE_RWX=y
CONFIG_VMAP_STACK=y

# Find memory errors before an attacker uses them
CONFIG_HARDENED_USERCOPY=y
CONFIG_FORTIFY_SOURCE=y
CONFIG_INIT_ON_ALLOC_DEFAULT_ON=y
CONFIG_SLAB_FREELIST_HARDENED=y

# Fewer entry points
# CONFIG_DEVMEM is not set
# CONFIG_KEXEC is not set
# CONFIG_USERFAULTFD is not set
CONFIG_SECURITY_DMESG_RESTRICT=y

# Accept signed modules only
CONFIG_MODULE_SIG=y
CONFIG_MODULE_SIG_FORCE=y
CONFIG_MODULE_SIG_SHA256=y
```

The kernel build ignores an option whose dependencies are missing. Verify the final `.config` with `bitbake -c kernel_configcheck -f virtual/kernel`, and on the target with `/proc/config.gz` in the development image. Some options cost performance: measure `INIT_ON_ALLOC_DEFAULT_ON` with your real workload.

**Module signing.** With `MODULE_SIG`, the kernel build creates a key if you do not provide one, and signs the modules with it. That is not suitable for a product:

- A new key for each build makes the build not reproducible.
- Out-of-tree modules need the same key, or `MODULE_SIG_FORCE` refuses them.

The class `kernel-modsign` in `meta-security/meta-integrity` uses a key that you supply, with `MODSIGN_KEY_DIR` or `MODSIGN_PRIVKEY` and `MODSIGN_X509`. The layer contains public example keys, which are for tests only. Stripping a module removes its signature, so the class disables the strip step of packaging.

On a device with a signed kernel and a `dm-verity` root file system, the modules are already protected at rest. Signatures then protect against another threat: an attacker who is `root` and loads a module from memory. If your kernel can be built without modules, `# CONFIG_MODULES is not set` is simpler and stronger.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| A binary has no RELRO or PIE | Its makefile ignores `CFLAGS` or `LDFLAGS`, or it is prebuilt | Fix the recipe. The `ldflags` QA check helps |
| `_FORTIFY_SOURCE requires compiling with optimization` | The code builds with `-O0` | Correct the options of the recipe, or remove the flag for it |
| A service fails with `status=31/SYS` | `SystemCallFilter` blocks a system call | Find the call in the journal, then add it |
| A production image accepts `root` without a password | `EXTRA_IMAGE_FEATURES` in `local.conf` | Build releases in CI, with a guard in the recipe |
| SSH clients warn at every reboot | Host keys in RAM on a read-only root | Store the keys on the data partition |
| `Loading of module with unavailable key is rejected` | Module signed with another key | Sign out-of-tree modules with the product key |

## Summary

- In 6.0, all distros use the security flags. Verify the binaries, not the variables.
- A production image is a separate recipe that refuses development features.
- Credentials and host keys are unique for each device, and persistent.
- systemd sandboxing gives the best result for the effort. MAC comes after it.
- Kernel hardening is a fragment, and signed modules need a key that you control.

The next chapter, [Verified boot and data protection](36-verified-boot.md), makes sure that this configuration is the one that runs.

## Review questions

1. The distro sets `-D_FORTIFY_SOURCE=2`, but a daemon was built without it. How can this happen, and how do you detect it?
2. Why is a guard in the production image recipe better than a rule in the wiki?
3. Why are SSH host keys in the image dangerous, and why are keys in RAM also a problem?
4. A service needs `/dev/i2c-1` and one TCP port. Name four systemd options that you would set.
5. What does module signing add on a device that already uses `dm-verity`?
