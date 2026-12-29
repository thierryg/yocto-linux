# Chapter 13. Packaging

An image is built from packages, not from recipes. This chapter follows the tree in `${D}` until it becomes packages with dependencies and scripts, then looks at what happens to these packages on a device.

## Objectives

After this chapter, you can:

- Predict which package receives a file, and move it to another one.
- Let the build compute library dependencies, and add only the ones it cannot see.
- Write package scripts that work at image creation, on the first boot, and during an upgrade.
- Set up a signed package feed, and say when a feed is the wrong update mechanism.

## 13.1 `PACKAGES`, `FILES`, and splitting order

`do_package` walks through `PACKAGES` in order. Each package takes the files that match its `FILES` patterns and that no earlier package has taken. The default order is:

```text
${PN}-src ${PN}-dbg ${PN}-staticdev ${PN}-dev ${PN}-doc ${PN}-locale ${PACKAGE_BEFORE_PN} ${PN}
```

The main package comes last because its patterns are wide: programs, versioned libraries, all of `${sysconfdir}`, and `${datadir}/${BPN}`. Hence the first rule of packaging: **a more specific package must come earlier.** To separate a tool from the main package, use `PACKAGE_BEFORE_PN`:

```bitbake
PACKAGE_BEFORE_PN = "${PN}-tools"
FILES:${PN}-tools = "${bindir}/boardinfo-dump"
```

With `PACKAGES += "${PN}-tools"`, the new package comes after `${PN}`, finds its file already taken, and stays empty.

```mermaid
flowchart TD
    D["image/ (D)"] --> P["Copy to package/ (PKGD)"]
    P --> S["Extract debug symbols to .debug,<br/>strip the binaries"]
    S --> N["Next package in PACKAGES"]
    N --> M["Take the files that match FILES<br/>and that nobody has taken"]
    M --> Q{{"More packages?"}}
    Q -->|Yes| N
    Q -->|No| L{{"Files left over?"}}
    L -->|Yes| E["QA error:<br/>installed-vs-shipped"]
    L -->|No| R["Compute shared library, pkg-config,<br/>and file dependencies"]
    R --> G["packages-split/ and pkgdata"]
```

*Figure D13.1. Package splitting.*

Three details:

- An empty package is not written, unless `ALLOW_EMPTY:<package>` is `"1"`. This is the case for `-dev` and `-dbg`, which carry dependencies.
- A file that no pattern matches stops the build with `installed-vs-shipped`. Package it, or delete it in `do_install`. Do not skip the test.
- An unversioned `libfoo.so` link goes to `-dev`, and `libfoo.so.1` goes to the main package. The program needs only the second one at run time.

`FILES:${PN} += "..."` extends the default patterns. `FILES:${PN} = "..."` replaces them, which is right for a package you create and usually wrong for the main one.

Configuration files that a user can edit belong in `CONFFILES:${PN}`. The package manager then keeps the local version during an upgrade.

## 13.2 Automatic runtime dependencies: shared libraries and `pkg-config`

`do_package` reads each ELF file after the split. For a library, it records the soname and the package that contains it in the `shlibs2` directory of `pkgdata`. For each `NEEDED` entry of a program, it looks up that database and adds the package to `RDEPENDS`, with a version when it knows one.

This is why `do_package` depends on `do_packagedata` of everything in `DEPENDS`, and why you should not write library packages by hand. The name would often be wrong as well: the `debian` class renames library packages after their soname, so the recipe `json-c` produces `libjson-c5`. The renaming happens when the package is written: `oe-pkgdata-util` and `RDEPENDS` still show `json-c`.

```bash
# In the build directory: what the build found
oe-pkgdata-util read-value RDEPENDS boardinfo
```

Two related mechanisms do the same for development. A `.pc` file with `Requires: zlib` makes the `-dev` package depend on the `-dev` package of zlib. The build also adds `RRECOMMENDS` from each `-dev` package to the `-dev` packages of its dependencies, and it does the same for `-dbg`. That is how an SDK or a debug image pulls in complete sets.

What no scan can find is your job:

- Programs started by name, and services reached over a socket
- Libraries opened with `dlopen()`
- Python, Lua, or shell modules
- Kernel modules and firmware

A script with `#!/usr/bin/python3` or `#!/bin/bash` is a special case. The RPM tools detect the interpreter, and the `file-rdeps` QA check reports a package that needs a file which none of its dependencies provides. `/bin/sh` is always accepted. So is `/usr/bin/env`, which means that a script with `#!/usr/bin/env python3` passes the check without its interpreter. Add `python3-core` yourself in that case.

## 13.3 `RDEPENDS`, `RRECOMMENDS`, `RCONFLICTS`, `RPROVIDES`, and `RREPLACES`

| Variable | Meaning | If the other package is missing |
|---|---|---|
| `RDEPENDS:${PN}` | Cannot work without it | The installation fails |
| `RRECOMMENDS:${PN}` | Useful, not required | It is skipped |
| `RSUGGESTS:${PN}` | Information only | Nothing happens |
| `RPROVIDES:${PN}` | Also answers to another name | |
| `RCONFLICTS:${PN}` | Cannot be installed together | The installation fails |
| `RREPLACES:${PN}` | Takes over the files of the other package | |

Versions go in parentheses: `RDEPENDS:${PN} = "acme-libs (>= 2.1)"`.

Kernel modules are the classic use of `RRECOMMENDS`. If the driver is built into the kernel, the module package does not exist. A hard dependency would stop the image for no reason:

```bitbake
RRECOMMENDS:${PN} += "kernel-module-can-raw"
```

A product can refuse a recommendation with `BAD_RECOMMENDATIONS`, or all of them with `NO_RECOMMENDATIONS = "1"`. The second option removes useful packages without notice, so test the image.

To rename a package without breaking devices that update from a feed, combine three variables:

```bitbake
# acme-agent replaces the former acme-daemon
RPROVIDES:${PN} = "acme-daemon"
RREPLACES:${PN} = "acme-daemon"
RCONFLICTS:${PN} = "acme-daemon"
```

```mermaid
classDiagram
    class recipe["training-hello_1.0.bb : Recipe"] {
        PN = training-hello
        PACKAGES = 7 names
    }
    class main["training-hello : Package"] {
        /usr/bin/training-hello
        /usr/lib/libgreeting.so.1
    }
    class dev["training-hello-dev : Package"] {
        /usr/include/greeting.h
        /usr/lib/libgreeting.so
    }
    class dbg["-dbg, -src : Packages"] {
        .debug files
        /usr/src/debug/...
    }
    class none["-doc, -locale, -staticdev"] {
        no file matched
        not written
    }
    class libc["glibc : Package"]
    recipe *-- none
    recipe *-- dbg
    recipe *-- dev
    recipe *-- main
    dev ..> main : RRECOMMENDS
    main ..> libc : RDEPENDS
```

*Figure D13.2. One recipe and its output packages.*

## 13.4 Package scripts, first-boot execution, and read-only root filesystems

A package can carry four scripts: `pkg_preinst`, `pkg_postinst`, `pkg_prerm`, and `pkg_postrm`. The difficulty is that they run in two worlds. When the image is created, they run on the build host, and `$D` holds the path of the root file system. During an upgrade on the device, `$D` is empty.

```bitbake
pkg_postinst:${PN}() {
    # Works in both cases: only edits a file.
    echo "/usr/lib/acme" >> $D${sysconfdir}/ld.so.conf

    if [ -z "$D" ]; then
        # On the device only: a running system is available.
        systemctl restart acme-agent
    fi
}
```

A script that needs the real device, for example to create a unique key, goes in `pkg_postinst_ontarget`:

```bitbake
pkg_postinst_ontarget:${PN}() {
    ${bindir}/acme-keygen -o ${sysconfdir}/acme/device.key
}
```

The build does not run it. It marks the package as not configured, and the `run-postinsts` service runs it during the first boot. If a normal `pkg_postinst` fails while the image is created, the build stops. Older releases postponed it to the first boot instead.

First-boot scripts have a cost: the boot is longer, a power failure can interrupt them, and they need a writable root. With `read-only-rootfs` in `IMAGE_FEATURES`, the build refuses the image if a package has a delayed script:

```text
The following packages could not be configured offline and rootfs is read-only: ...
```

This message is a design review, not an obstacle. In a product, generate device data in a service with `ConditionPathExists=!`, which writes to the data partition. Everything else should happen when the image is built.

Most scripts exist already in classes. Before you write one, check `systemd`, `useradd`, and `update-alternatives` ([Section 12.2](12-classes.md#122-systemd-useradd-update-alternatives-and-update-rcd)).

## 13.5 Dynamic packages with `do_split_packages`

Plugins, drivers, and language modules arrive in numbers that change with each version. `do_split_packages()` creates one package for each file that matches a regular expression:

```bitbake
PACKAGES_DYNAMIC = "^${PN}-plugin-.*"

python populate_packages:prepend() {
    plugindir = d.expand("${libdir}/acme/plugins")
    created = do_split_packages(d, plugindir,
        r"^lib(.*)\.so$",
        "${PN}-plugin-%s",
        "Acme plugin for %s",
        extra_depends="", prepend=True)
    # Image recipes can install this package to get every plugin.
    d.setVar("RDEPENDS:" + d.getVar("PN") + "-plugins", " ".join(sorted(created)))
}

PACKAGES =+ "${PN}-plugins"
ALLOW_EMPTY:${PN}-plugins = "1"
```

- The group in the regular expression becomes the `%s` of the name and of the description. Characters that are illegal in a package name are converted.
- `extra_depends` is `${PN}` by default. Pass an empty string if a plugin does not need the main package.
- `PACKAGES_DYNAMIC` tells BitBake, at parse time, that this recipe can provide such names. Without it, an image that lists `acme-plugin-mqtt` stops with `Nothing RPROVIDES`.

The files must not be taken by an earlier package. The function appends its packages to `PACKAGES` by default, so the main package wins for anything under `${libdir}/${BPN}`. `prepend=True` solves this. The function returns the names in no fixed order: sort them, or the package metadata changes from one build to the next.

## 13.6 RPM, IPK, and DEB back ends

`PACKAGE_CLASSES` selects one or more formats. The first one builds the images.

| | RPM | IPK | DEB |
|---|---|---|---|
| Class | `package_rpm` | `package_ipk` | `package_deb` |
| Tool on the device | `dnf` | `opkg` | `apt` |
| Footprint on the device | Largest: Python and a database | Smallest | Medium |
| Reason to choose it | Delta tools, transactions, enterprise habits | Small devices, simple feeds | Debian habits |

The metadata is the same for the three, with small differences in version comparison and in script order. OE-Core uses IPK when the distro sets nothing. Set the variable explicitly in your distro ([Chapter 18](../part-04-layers-distro-machine-image/18-distro-configuration.md)), and do not change it during the life of a product that updates from a feed.

If the device has no package manager, the format matters only for build speed. `package-management` in `IMAGE_FEATURES` decides whether the database and the tool stay in the image.

## 13.7 Package feeds: `PACKAGE_FEED_URIS`, server setup, signing, and the limits of upgrades in the field

A feed is the `tmp/deploy/ipk` (or `rpm`, `deb`) directory behind an HTTP server, with an index:

```bash
# In the build directory, after each build that publishes packages
bitbake package-index
rsync -a --delete tmp/deploy/ipk/ feeds.example.com:/srv/feeds/acme-2/ipk/
```

The image gets the configuration of the client:

```bitbake
# conf/distro/acme.conf
IMAGE_FEATURES:append = " package-management"
PACKAGE_FEED_URIS = "https://feeds.example.com/acme-2"
PACKAGE_FEED_BASE_PATHS = "ipk"
PACKAGE_FEED_ARCHS = "all cortexa53 acme_gateway"
```

The final addresses are the combinations of the three variables, such as `https://feeds.example.com/acme-2/ipk/cortexa53`.

A feed needs a PR server. Without it, two builds of the same version with different patches have the same package version, and the device sees nothing to upgrade. Use one server for all the builders, and back up its database: losing it makes versions go backward.

Sign the feed. `INHERIT += "sign_package_feed"` signs the index, with `PACKAGE_FEED_GPG_NAME` and `PACKAGE_FEED_GPG_PASSPHRASE_FILE`. `sign_rpm` and `sign_ipk` sign the packages themselves. Then verify that the **device** refuses a bad signature. The default `opkg.conf` of OE-Core leaves `check_signature` commented out, so signing alone changes nothing for an IPK feed.

Know the limits before you choose this method for a product in the field:

- An upgrade is not atomic. A power failure in the middle leaves a mix of versions.
- Each device can end up with its own combination of packages, which nobody has tested.
- The kernel, the bootloader, and the partition table do not fit the model well.
- The root file system must be writable, which excludes `dm-verity`.

Feeds are excellent on a developer's desk and for lab devices. For unattended products, update complete images with a rollback ([Chapter 37](../part-08-security-compliance/37-ota-updates.md)).

## 13.8 Queries with `oe-pkgdata-util`

`oe-pkgdata-util` reads `tmp/pkgdata/<machine>/`, so it answers for what has been **built** or restored from the cache, not for what the layers could build.

| Question | Command |
|---|---|
| Which packages does this recipe produce? | `oe-pkgdata-util list-pkgs -p boardinfo` |
| What is in them? | `oe-pkgdata-util list-pkg-files -p boardinfo` |
| Which package has this file? | `oe-pkgdata-util find-path '*/libjson-c.so*'` |
| Which recipe made this package? | `oe-pkgdata-util lookup-recipe libjson-c5` |
| What does it depend on? | `oe-pkgdata-util read-value RDEPENDS boardinfo` |
| What is its version and size? | `oe-pkgdata-util package-info boardinfo` |

Runtime names can differ from recipe names because of the `debian` class. `oe-pkgdata-util lookup-pkg json-c` translates one into the other. `lookup-recipe` and `package-info` expect the runtime name. The other commands use the name from the recipe, unless they have an `-r` option.

For the history of sizes and dependencies between builds, use `buildhistory` ([Chapter 29](../part-07-quality-ci/29-build-quality.md)).

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `installed-vs-shipped` | Files under a path that no `FILES` matches, such as `/usr/local` or `/opt` | Fix the prefix, or extend `FILES` |
| A new package is empty | It comes after `${PN}` in `PACKAGES` | Use `PACKAGE_BEFORE_PN` |
| `file-rdeps`: requires `/usr/bin/python3`, but no providers | A script without its interpreter | Add `RDEPENDS:${PN} = "python3-core"` |
| `Nothing RPROVIDES 'x-plugin-y'` | Missing `PACKAGES_DYNAMIC`, or the plugin is not built | Compare with `list-pkgs -p` |
| The image fails with `Postinstall scriptlets of [...] have failed` | A script needs the target | Use `pkg_postinst_ontarget`, or move the work to a service |
| Devices see no upgrade | `PR` did not change | Set up a PR server |

## Summary

- The first package in `PACKAGES` that matches a file takes it. Specific packages come first.
- Library dependencies are computed from the binaries. Declare only what is invisible.
- Package scripts run on the build host and on the device. Test `$D`, and avoid first-boot work.
- `do_split_packages` and `PACKAGES_DYNAMIC` work together.
- Feeds need a PR server and signatures that the device enforces. They are not a safe update system for the field.

Practice with [Lab 6](../../labs/lab-06-reusable-class/README.md).

## Review questions

1. You add `PACKAGES += "${PN}-cli"` and `FILES:${PN}-cli = "${bindir}/acme-cli"`. The package is not created. Explain, and fix it.
2. Why should a kernel module be in `RRECOMMENDS` and not in `RDEPENDS`?
3. A `pkg_postinst` script runs `systemctl restart app`. What happens when the image is created, and how do you correct the script?
4. The build of a read-only image stops because a package "could not be configured offline". Name two ways to solve it.
5. A team rebuilds a package with a security patch and publishes it to the feed. The devices do not install it. What is missing?
6. Your feed index is signed. How do you prove that the signature protects the devices?
