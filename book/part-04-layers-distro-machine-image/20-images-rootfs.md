# Chapter 20. Images and root filesystems

An image recipe turns packages into something a device can boot. This chapter follows the path from a package list to a file, and covers the decisions that matter in production: content, users, format, size, and where the state lives.

## Objectives

After this chapter, you can:

- Write an image recipe and separate development from production.
- Explain what happens between `do_rootfs` and `do_image_complete`, and add your own step at the right place.
- Choose a filesystem type, and define a new image type or conversion.
- Build an initramfs, a read-only root filesystem, and a writable state area.

## 20.1 `image.bbclass`, `core-image`, and `IMAGE_INSTALL`

An image is a recipe that inherits `image`, usually through `core-image`. It compiles nothing. Its input is a list of **packages**, not recipes:

```bitbake
# recipes-core/images/acme-image.bb
SUMMARY = "ACME gateway production image"
LICENSE = "MIT"

IMAGE_INSTALL = "\
    packagegroup-core-boot \
    packagegroup-acme-base \
    ${CORE_IMAGE_EXTRA_INSTALL} \
"
IMAGE_LINGUAS = ""

inherit core-image
```

`core-image` adds a set of image features and a default for `IMAGE_INSTALL`: `packagegroup-core-boot`, `packagegroup-base-extended`, and `CORE_IMAGE_EXTRA_INSTALL`. An explicit assignment, as above, replaces this default and gives you control of the content.

The package manager receives `IMAGE_INSTALL`, the packages of the enabled image features, and the dependencies of both. To know why a package is present, use the dependency data and not a guess:

```bash
# In the build directory
bitbake -g acme-image           # writes task-depends.dot and pn-buildlist
oe-pkgdata-util find-path /usr/sbin/sshd
less tmp/deploy/images/qemuarm64/acme-image-qemuarm64.rootfs.manifest
```

> **Warning:** In `local.conf`, use `IMAGE_INSTALL:append = " strace"` with a leading space. With `+=`, the assignment comes before the `?=` default of the class, so the default is lost and the image does not boot. For a test, `CORE_IMAGE_EXTRA_INSTALL` is safer.

## 20.2 `IMAGE_FEATURES`, package groups, and `extrausers`

An image feature is a named option of the image. There are three kinds:

| Kind | Examples | Effect |
|---|---|---|
| Package list | `ssh-server-dropbear`, `package-management`, `tools-debug` | Installs the packages in `FEATURE_PACKAGES_<name>` |
| Complementary packages | `dev-pkgs`, `dbg-pkgs`, `ptest-pkgs` | For each installed package, adds the matching `-dev`, `-dbg`, or `-ptest` package |
| Behavior | `read-only-rootfs`, `empty-root-password`, `serial-autologin-root` | Changes how the filesystem is built |

You can define your own:

```bitbake
FEATURE_PACKAGES_acme-diagnostics = "packagegroup-acme-diagnostics"
IMAGE_FEATURES += "acme-diagnostics"
```

A name that is neither a known behavior nor a `FEATURE_PACKAGES` entry makes BitBake skip the recipe: `is not a valid image feature`.

> **Legacy LTS (5.0):** The feature `debug-tweaks` grouped several insecure settings. It no longer exists in 6.0. List what you need: `allow-empty-password`, `allow-root-login`, `empty-root-password`, and `post-install-logging`.

A **package group** is a recipe that contains only dependencies. Use it for a set of packages that several images share. An image feature is a switch of one image; a package group is content with a version and a review history.

`extrausers` changes accounts while the root filesystem is built. Use it for accounts that belong to the image. An account that belongs to a service goes in the recipe of the service, with `useradd` (Chapter 12).

```bitbake
inherit extrausers

# Hash from: openssl passwd -6. Escape each $ with a backslash.
OPS_HASH = "\$6\$Zk1x...\$..."
EXTRA_USERS_PARAMS = "\
    useradd -p '${OPS_HASH}' operator; \
    usermod -L root; \
"
```

Each command ends with a semicolon. A password hash that is identical on all devices is a shared secret. In production, prefer locked passwords and keys that are created for each device.

## 20.3 Separate development and production images

The production image is the reference, and the development image adds to it:

```bitbake
# recipes-core/images/acme-image-dev.bb
require acme-image.bb

SUMMARY = "ACME gateway development image: never ship it"

IMAGE_FEATURES += "\
    allow-empty-password \
    allow-root-login \
    empty-root-password \
    ssh-server-dropbear \
"
IMAGE_INSTALL += "strace"
```

The direction matters. If production is "development minus the tools", then each new debug feature reaches customers until somebody remembers to remove it.

Two images from one build share all packages, so the second one costs only the creation of a filesystem. Both contain the **same binaries**. This is the purpose: a test on the development image is meaningful for the production image. Do not change compiler flags or `DISTRO_FEATURES` between them.

Add a check that stops an insecure production build, instead of a note in a wiki:

```bitbake
# In acme-image.bb
python () {
    forbidden = {"empty-root-password", "allow-root-login"}
    found = forbidden & set(d.getVar("IMAGE_FEATURES").split())
    if found and not d.getVar("PN").endswith("-dev"):
        raise bb.parse.SkipRecipe("not allowed in production: %s" % " ".join(sorted(found)))
}
```

## 20.4 Root filesystem construction: package manager, post-install scripts, and post-process commands

Several tasks lead from packages to files in the deploy directory:

```mermaid
sequenceDiagram
    participant P as Package<br/>manager
    participant R as do_rootfs
    participant I as do_image
    participant T as do_image_ext4<br/>do_image_wic
    participant C as do_image_<br/>complete
    R->>P: install
    P-->>R: files
    R->>R: post-process,<br/>then cleanup
    Note over R: do_image_qa tests<br/>the result
    R->>I: IMAGE_ROOTFS
    I->>I: preprocess
    I->>T: for each type
    T->>T: IMAGE_CMD,<br/>conversions
    T->>C: IMGDEPLOYDIR
    C->>C: post-process,<br/>publish
```

*Figure D20.1. From `do_rootfs` to `do_image_complete`.*

`do_rootfs` runs Python classes from `meta/lib/oe/`. The package format selects the implementation:

```mermaid
classDiagram
    class Rootfs {
        <<abstract>>
        +create()
        #_create()
        #_get_delayed_postinsts()
        #_uninstall_unneeded()
    }
    class DpkgOpkgRootfs
    class IpkRootfs["PkgRootfs (ipk)"]
    class DebRootfs["PkgRootfs (deb)"]
    class RpmRootfs["PkgRootfs (rpm)"]
    class PackageManager {
        <<abstract>>
        +update()
        +install(pkgs)
        +remove(pkgs)
        +install_complementary(globs)
        +run_intercepts()
    }
    class OpkgDpkgPM
    class OpkgPM
    class DpkgPM
    class RpmPM
    Rootfs <|-- DpkgOpkgRootfs
    DpkgOpkgRootfs <|-- IpkRootfs
    DpkgOpkgRootfs <|-- DebRootfs
    Rootfs <|-- RpmRootfs
    PackageManager <|-- OpkgDpkgPM
    OpkgDpkgPM <|-- OpkgPM
    OpkgDpkgPM <|-- DpkgPM
    PackageManager <|-- RpmPM
    IpkRootfs --> OpkgPM : pm
    DebRootfs --> DpkgPM : pm
    RpmRootfs --> RpmPM : pm
```

*Figure D20.2. Root filesystem and package manager classes.*

**Post-install scripts** run during the build, with `$D` set to the root filesystem. A script that needs the real device goes in `pkg_postinst_ontarget`, and runs at the first boot. With `read-only-rootfs`, a delayed script is an error: `The following packages could not be configured offline and rootfs is read-only`. The best fix is a script that works offline, or a systemd service that creates its data in a writable place.

**Hooks** let an image change the result. Choose the latest one that still sees what you need:

| Variable | Runs | Typical use |
|---|---|---|
| `ROOTFS_POSTINSTALL_COMMAND` | After the package installation, before the intercepts | Rarely needed |
| `ROOTFS_POSTPROCESS_COMMAND` | After the installation | Create a mount point, remove documentation |
| `IMAGE_PREPROCESS_COMMAND` | Before all image types | Last change common to all formats |
| `IMAGE_POSTPROCESS_COMMAND` | After all image types | Work on the generated files |

```bitbake
ROOTFS_POSTPROCESS_COMMAND += "acme_mount_points"
acme_mount_points() {
    install -d ${IMAGE_ROOTFS}/data
}
```

Keep hooks short. A hook is invisible to the package manager and to the package tests, so a real file belongs in a package. Hooks also run in every image that inherits the setting.

## 20.5 `IMAGE_FSTYPES`: ext4, SquashFS, EROFS, UBI, and archives

`IMAGE_FSTYPES` lists the formats to generate. Each entry is a type, with optional conversions separated by dots: `ext4.zst` is a compressed ext4 filesystem.

| Type | Access | Use it for |
|---|---|---|
| `ext4` | Read-write | eMMC and SD cards, development, data partitions |
| `squashfs-zst`, `squashfs-xz` | Read-only, compressed | Small read-only root filesystems |
| `erofs`, `erofs-lz4` | Read-only, optional compression | Read-only root filesystems where read latency matters |
| `ubi`, `ubifs` | Read-write | Raw NAND flash, never eMMC |
| `tar` | Archive | NFS root, containers, the input of some update tools |
| `cpio` | Archive | Initramfs |
| `wic` | Partitioned disk | A complete device (Chapter 21) |

Points to consider:

- eMMC and SD cards contain their own flash translation layer. UBI is for raw flash, and needs the geometry of the chip in `MKUBIFS_ARGS` and `UBINIZE_ARGS`. The machine configuration is the right place for both.
- A read-only filesystem removes corruption at power loss for the root partition, and it is a condition for dm-verity (Chapter 36).
- Compression ratio, read speed, and memory use depend on your data and your storage. Measure on the target.
- The kernel must support the format. For the root filesystem, the driver must be built in or present in an initramfs.

Use `+=` in a machine file to add a type and `=` in the product image to generate only what you ship. Each unused type costs time and disk space in every build.

## 20.6 Custom image types and conversions: `IMAGE_CMD`, `CONVERSIONTYPES`, and `CONVERSION_CMD`

A **type** creates a file from `IMAGE_ROOTFS`. A **conversion** transforms the file of any type. Both are a few lines in a class that `IMAGE_CLASSES` adds to the images:

```bitbake
# meta-acme/classes-recipe/image_types_acme.bbclass

# A conversion: prefix the file with a 16-byte header for the factory tool.
CONVERSIONTYPES += "acmehdr"
CONVERSION_CMD:acmehdr = "\
    { printf 'ACMEIMG1%08x' $(stat -c %s ${IMAGE_NAME}.${type}); \
      cat ${IMAGE_NAME}.${type}; } > ${IMAGE_NAME}.${type}.acmehdr"

# A type: an archive with the configuration directory only.
IMAGE_CMD:etctar () {
    tar -C ${IMAGE_ROOTFS} -cf ${IMGDEPLOYDIR}/${IMAGE_NAME}.etctar .${sysconfdir}
}
do_image_etctar[depends] += "tar-replacement-native:do_populate_sysroot"
```

```bitbake
# In the image recipe or a configuration file
IMAGE_CLASSES += "image_types_acme"
IMAGE_FSTYPES += "etctar ext4.acmehdr"
```

BitBake generates one task for each type, here `do_image_etctar` and `do_image_ext4`. The conversions of a type run inside the task of that type. Details that cause most errors:

- `IMAGE_CMD` writes to `${IMGDEPLOYDIR}/${IMAGE_NAME}.<type>`. A conversion runs in that directory, reads `${IMAGE_NAME}.${type}`, and adds its own suffix.
- Declare the native tools: `do_image_<type>[depends]` for a type, and `CONVERSION_DEPENDS_<name>` for a conversion. The latter uses an underscore, not an override.
- When a type needs another type, for example a container for an ext4 file, write `IMAGE_TYPEDEP:mytype = "ext4"`.
- A `-` or a `.` in a type name becomes `_` in the task name.

An entry that nobody defines stops the build: `No IMAGE_CMD defined for IMAGE_FSTYPES entry`.

## 20.7 Initramfs images and bundling with the kernel

An initramfs is a small root filesystem in memory. The kernel runs it first, and it prepares the real one. You need it when the root filesystem requires work that the kernel does not do alone, such as dm-verity, encryption, or a choice between slots.

It is an ordinary image recipe with a `cpio` type. OE-Core provides `core-image-initramfs-boot` and the recipe `initramfs-framework`, whose modules run in order: load drivers, find the root filesystem, and switch to it.

```bitbake
# conf/machine/acme-gateway.conf or the distro: NOT an image recipe
INITRAMFS_IMAGE = "acme-initramfs"
INITRAMFS_IMAGE_BUNDLE = "1"
```

| Method | Result | Consequence |
|---|---|---|
| Separate file | The bootloader loads the kernel and the initramfs | Flexible, but you must sign two files |
| `INITRAMFS_IMAGE_BUNDLE = "1"` | One kernel file that contains the initramfs | One file to load and verify; the kernel is linked again when the initramfs changes |
| FIT image or UKI | One signed container for the kernel, device tree, and initramfs | The usual choice for verified boot (Chapters 23 and 36) |

Set both variables in a configuration file, because the kernel recipe reads them. A value in the image recipe is not visible there.

Do not put the kernel image in the initramfs. With a bundled initramfs this creates a circular dependency. `INITRAMFS_MAXSIZE` protects you from a large result; its default is 131072 KiB. To build the initramfs with another C library, use `INITRAMFS_MULTICONFIG` (Chapter 22).

## 20.8 Read-only root filesystem and state management with overlays

`IMAGE_FEATURES += "read-only-rootfs"` prepares the image: the root entry of `/etc/fstab` becomes read-only, SSH host keys move to a volatile or writable location, and packages that serve only installation are removed. It does not by itself protect the partition. The kernel command line must also contain `ro`.

Then decide, for each writable path, how long the data must live:

| Lifetime | Mechanism | Example |
|---|---|---|
| Until the next boot | `tmpfs`, `volatile-binds` | `/var/cache`, `/run` |
| Until a factory reset, across updates | Data partition | `/data`, device identity, application database |
| Changes on top of a shipped directory | OverlayFS on the data partition | Configuration of a third-party service |

With systemd, `volatile-binds` makes paths such as `/var/lib` writable in memory. The content disappears at reboot. Many teams discover this when a device forgets its settings.

The `overlayfs` class gives persistent storage to selected directories. The machine names the mount point, and the recipe names the paths:

```bitbake
# conf/machine/acme-gateway.conf
OVERLAYFS_MOUNT_POINT[data] = "/data"
```

```bitbake
# In the recipe of the service
inherit overlayfs
OVERLAYFS_WRITABLE_PATHS[data] = "${localstatedir}/lib/acme-agent"
```

The class generates the systemd units. It requires `systemd` and `overlayfs` in `DISTRO_FEATURES`, a kernel with OverlayFS, and a mount unit or an `fstab` entry for `/data`. The image fails its tests if the mount is missing.

`/etc` is special, because the init system reads it before it mounts anything. The image feature `overlayfs-etc` installs a small `preinit` script that mounts the overlay first.

> **Warning:** An overlay hides updates. After a device modifies `/etc/foo.conf`, an update that ships a new `/etc/foo.conf` has no visible effect. Keep overlays small, and define what happens to the upper layer during an update (Chapter 37).

## 20.9 Root filesystem size control

BitBake computes the size of a writable filesystem from the content:

```text
size = max(content x IMAGE_OVERHEAD_FACTOR, IMAGE_ROOTFS_SIZE) + IMAGE_ROOTFS_EXTRA_SPACE
```

The result is rounded up to `IMAGE_ROOTFS_ALIGNMENT`. The defaults are a factor of 1.3 and a minimum of 65536 KiB. On a partition of fixed size, the size in the `.wks` file decides (Chapter 21).

Set a limit so that growth is a decision:

```bitbake
# KiB. The build fails above this value.
IMAGE_ROOTFS_MAXSIZE = "262144"
```

To reduce the size, start with the largest contributors:

```bash
# In the build directory
oe-pkgdata-util list-pkgs -r busybox
head buildhistory/images/*/glibc/acme-image/installed-package-sizes.txt
```

The second command needs the `buildhistory` class (Chapter 29). Usual gains, in order of effort:

1. Remove packages nobody uses, by a better package group.
2. Opt out of distro features, which removes whole dependency chains.
3. Set `IMAGE_LINGUAS = ""`, and use `BAD_RECOMMENDATIONS` or `NO_RECOMMENDATIONS` for optional packages.
4. Disable options of a recipe with `PACKAGECONFIG`.
5. Use a compressed read-only filesystem.

`NO_RECOMMENDATIONS = "1"` also removes kernel modules and firmware that arrive as recommendations. Test the board completely after you set it.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `nothing provides foo` during `do_rootfs` | `IMAGE_INSTALL` contains a recipe name, or an empty package | List packages with `oe-pkgdata-util list-pkgs -r <recipe>` |
| The image lost its base packages | `IMAGE_INSTALL +=` in `local.conf` | Use `:append`, or an image recipe |
| `is not a valid image feature` | A feature that no longer exists, such as `debug-tweaks` | Replace it with the detailed features |
| `could not be configured offline and rootfs is read-only` | A post-install script needs the target | Make the script work offline, or use a service |
| `The rootfs size ... exceeds IMAGE_ROOTFS_MAXSIZE` | The content grew | Compare the manifests, then decide |
| The initramfs is not in the kernel | `INITRAMFS_IMAGE_BUNDLE` is set in an image recipe | Set it in the machine or distro configuration |
| Settings disappear at reboot | The path is on `volatile-binds` | Move the data to the data partition |

## Summary

- An image installs packages. Package groups hold content, image features hold options.
- The development image extends the production image, and both use the same binaries.
- `do_rootfs` creates one directory. Each image type then has its own task, and `do_image_complete` publishes the files.
- A new format needs an `IMAGE_CMD` or a `CONVERSION_CMD`, plus its native dependencies.
- With a read-only root filesystem, choose the lifetime of every writable path.

Practice with [Lab 9](../../labs/lab-09-ab-disk-image/README.md).

## Review questions

1. Why is `IMAGE_INSTALL += "strace"` in `local.conf` dangerous, and what do you write instead?
2. A file must be present in all images of the product. Why is a package better than a `ROOTFS_POSTPROCESS_COMMAND`?
3. You set `IMAGE_FSTYPES = "ext4.zst ext4.bmap"`. How many image tasks create an ext4 filesystem?
4. Why must `INITRAMFS_IMAGE` be set in a configuration file?
5. A device with a read-only root filesystem loses its Wi-Fi password at each reboot. Give the likely cause and two solutions.
