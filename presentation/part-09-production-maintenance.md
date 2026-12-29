# Part IX: Production and maintenance

Fast builds, small images, and ten years of updates

## Agenda

| Chapter | Subject | Lab |
|---|---|---|
| 38 | Performance: build, boot, footprint, latency | |
| 39 | Long-term maintenance and migration | Lab 18 |
| 40 | Containers and virtualization | |

> **Trainer:** Ask for the release that each participant ships today, and the end date of its support. Keep the answers for Chapter 39.

## Measure the build first

```bash
$OE/scripts/buildstats-summary --sort duration \
    --shortest 60
$OE/scripts/pybootchartgui/pybootchartgui.py \
    -f svg -o chart.svg tmp/buildstats/20261202090000
```

| Pattern in the chart | Limit |
|---|---|
| CPU at 100% | The host, or missing cache |
| One or two long bars | A serial chain |
| Low CPU, high I/O wait | The disk |

## Build tuning, in this order

1. Cache hit rate: read the "Sstate summary" line
2. Unneeded work: who pulls LLVM or Rust?
3. Parallelism: two variables that multiply
4. Pressure limits
5. Memory-hungry recipes: limit them one by one
6. Storage: local NVMe for `TMPDIR`

> **Trainer:** Many teams start with number 3. Show that a better hit rate gains more than any thread setting.

## Pressure limits

```bitbake
# conf/site.conf of a shared build host
BB_PRESSURE_MAX_CPU = "20000"
BB_PRESSURE_MAX_IO = "20000"
BB_LOADFACTOR_MAX = "1.5"

PARALLEL_MAKE:pn-clang = "-j 8"
```

- BitBake stops launching tasks when the host is saturated.
- Values of the project's Autobuilder: a starting point.

## Boot time: the method

{{diagram D38.1}}

> **Trainer:** Insist on the first box. The login prompt is almost never the requirement. Ask what the user of their product waits for.

## Boot time: before and after

![Two boot timelines, before and after the optimization](../illustrations/i38.1-boot-timeline.svg)

## Boot time: typical causes

| Stage | Look for |
|---|---|
| Firmware | Boot delay, USB and network scan, image size |
| Kernel | Console output, probes of unused drivers |
| User space | `network-online.target`, first-boot scripts |

`systemd-analyze critical-chain <unit>` shows what delays you. `blame` does not.

## Footprint: act at the highest level

| Level | Example |
|---|---|
| Image | Remove a package group |
| Distro | `DISTRO_FEATURES_OPTED_OUT += "x11"` |
| Recipe | `PACKAGECONFIG:remove:pn-curl = "ldap"` |
| Compiler | `-Os` |
| C library | `TCLIBC = "musl"` |
| File system | SquashFS, EROFS |

Start with `installed-package-sizes.txt` from `buildhistory`.

## Real time is a validated maximum

| Option | Worst-case latency |
|---|---|
| Standard kernel, `SCHED_FIFO` | Not bounded |
| `linux-yocto-rt` | Tens to hundreds of µs |
| Microcontroller with an RTOS | Microseconds |

- Full load, highest temperature, at least one day
- Look at the maximum, not at the average
- QEMU results have no value

## Update policy

| Event | Frequency | Validation |
|---|---|---|
| Point release | 1 to 3 months | Automated tests, field trial |
| LTS change | 2 to 4 years | Complete |
| Emergency fix | When needed | Affected function |

Write it before the first release: branch, maximum delay, migration dates, end of support.

## Product life against LTS windows

{{diagram D39.2}}

> **Trainer:** Each participant draws the same chart for a product of their own. The dates after 2028 assume that the two-year rhythm continues.

## Reduce local changes

1. **Delete** it: upstream fixed the problem
2. **Configure** instead of patching
3. **Send it upstream**
4. **Isolate** it in an append, never a copied recipe
5. **Keep it**, with a documented reason

`bitbake-layers show-appends` and `show-overlayed` give the list.

## Migration process

{{diagram D39.1}}

> **Trainer:** Two steps are often skipped: the frozen reference at the start, and the comparison at the end. Without them, nobody can say what else changed.

## Four waves of problems

| Wave | Detected by |
|---|---|
| Layer | Parse of `layer.conf` |
| Configuration | Parse and sanity checks |
| Recipe | Parse and first tasks |
| **Behavior** | **Nobody** |

The build succeeds, and the product is different.

## 5.0 to 6.0: changes that stop the build

| In 5.0 | In 6.0 |
|---|---|
| `S = "${WORKDIR}"` | `S = "${UNPACKDIR}"` |
| `S = "${WORKDIR}/git"` | Delete the line |
| Git URL without `branch=` | Add it |
| `debug-tweaks` | List the features |
| `DISTRO_FEATURES_BACKFILL_CONSIDERED` | `DISTRO_FEATURES_OPTED_OUT` |
| `INHERIT += "cve-check"` | Fragment `core/yocto/sbom-cve-check` |
| `.wks` files in `wic/` | `files/wic/` |

## 5.0 to 6.0: silent changes

- `DISTRO_FEATURES` receives all defaults: `x11`, `wayland`, `bluetooth`...
- `INIT_MANAGER` defaults to systemd
- `/var/log` becomes volatile if you only delete `VOLATILE_LOG_DIR`
- Network interface names can change
- `CFLAGS +=` also applies to native tools

```bitbake
DISTRO_FEATURES = "acl ipv4 ipv6 seccomp vfat xattr"
DISTRO_FEATURES_OPTED_OUT = "*"
```

## Prepare for 6.1

| Change | Today |
|---|---|
| `LICENSE` is an SPDX expression | Use exact SPDX identifiers |
| `LicenseRef-` for custom licenses | List the recipes concerned |
| `GROUPMEMS_PARAM` removed | Find its users |
| `oe.utils.any_distro_features()` removed | `bb.utils.contains_any()` |

Do not ship 6.1 for this: its support ends in April 2027.

## Contribute upstream

```bash
b4 prep -n busybox-shadow -f origin/master
# ... git commit -s ...
b4 prep --edit-cover
b4 send --reflect
b4 send
```

- `master` first, then the stable branches
- One change for each commit, with a reason
- `Upstream-Status: Submitted` in your layer while you wait

## Lab 18: Migrate a layer

- Start: `meta-acme`, a small product layer for 5.0
- Reach a clean parse on 6.0, one commit for each message
- Fix the recipes that fail at build time
- Find the change that nobody reports
- Build and boot the image

**Result:** the layer builds without deprecation warnings.

> **Trainer:** Do not reveal that DISTRO_FEATURES is the silent change. Ask those who finish early to compare the list of tasks before and after they opt out of the defaults.

## Containers: the stack

| Level | Recipes |
|---|---|
| Engine | `docker-moby`, `podman` |
| Runtime | `runc`, `crun` |
| Tools | `skopeo`, `umoci` |
| Orchestrator | `k3s` |

```bitbake
DISTRO_FEATURES:append = " virtualization"
CONTAINER_PROFILE = "podman"
```

## An OCI image from recipes

```bitbake
require recipes-extended/images/container-base.bb

IMAGE_INSTALL:append = " acme-agent"
OCI_IMAGE_ENTRYPOINT = "/usr/bin/acme-agent"
OCI_IMAGE_TAG = "2.3.0"
```

- Same patches, flags, and SBOM format as the host
- `container-cross-install` puts it in the host image

## Host and containers

{{diagram D40.1}}

> **Trainer:** Test the design with one question: does the device boot, connect, and update itself when every container is broken?

## The price of the split

- **SBOM**: one for the host, one for each container digest
- **Updates**: two channels, with signatures and rollback
- **Footprint**: the engine, plus one C library for each container
- **Security**: all containers share the host kernel

For one application by one team, a sandboxed systemd service has fewer parts.

## Recap

- Measure, change one thing, measure again.
- Decide the migration date when the product starts.
- Every local change is future work.
- Errors are easy. New defaults are silent.
- Take containers when the organization needs them.
