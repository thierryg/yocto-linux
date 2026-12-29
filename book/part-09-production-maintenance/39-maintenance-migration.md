# Chapter 39. Long-term maintenance and migration

A product that stays in the field for ten years crosses several Yocto releases. This chapter defines an update policy, gives a method to migrate, and applies it to the move from Scarthgap 5.0 to Wrynose 6.0.

## Objectives

After this chapter, you can:

- Write an update policy that matches the support windows.
- Keep the difference with upstream small and visible.
- Migrate a set of layers in a controlled order, and prove that the result is equivalent.
- Handle each incompatible change between 5.0 and 6.0, including the silent ones.
- Send a fix upstream.

## 39.1 Update policy: point releases, LTS changes, and support windows

Three rhythms coexist in a product:

| Event | Frequency | Content | Validation |
|---|---|---|---|
| Point release or stable branch update | Every one to three months | Security and bug fixes, same versions in general | Automated tests, short field trial |
| LTS change | Every two to four years | New compiler, C library, kernel, init system, and metadata rules | Complete, as for a new product |
| Emergency fix | When needed | One patch | Tests of the affected function |

Write the policy before the first release. It needs four statements:

1. Which branch the product follows, and who merges it.
2. The maximum delay between a point release and its integration, for example 30 days.
3. The date when the migration to the next LTS starts, and the date when it must end.
4. What happens to devices that no longer receive updates.

For the third statement, use the calendar. An LTS lasts four years, and a new one appears every two years. If you change at each LTS, each migration is small, and you always have two years of margin. If you skip one, you have half as many projects, but each covers twice as many changes, and the margin is gone: your release ends when the target release appears.

```mermaid
gantt
    dateFormat YYYY-MM
    axisFormat %Y
    todayMarker off
    title Product shipped from 2025 to 2032 and supported until 2034
    section LTS support
    5.0 Scarthgap         :a, 2024-04, 2028-04
    6.0 Wrynose           :b, 2026-04, 2030-04
    Next LTS (assumed)    :c, 2028-04, 2032-04
    Following LTS (assumed) :d, 2030-04, 2034-04
    section Product base
    Ships on 5.0          :done, p1, 2025-01, 2027-06
    Ships on 6.0          :p2, 2027-06, 2029-06
    Ships on next LTS     :p3, 2029-06, 2031-06
    Ships on following LTS :p4, 2031-06, 2034-04
    section Migration work
    5.0 to 6.0            :crit, m1, 2026-12, 2027-06
    6.0 to next           :crit, m2, 2028-12, 2029-06
    Next to following     :crit, m3, 2030-12, 2031-06
```

*Figure D39.2. Product life against LTS windows.*

The dates after 2028 assume that the project keeps its two-year rhythm. Notice the end of the product life: the last migration must bring a release whose window covers it.

> **Note:** Never wait for the last months of the window. The effort of a migration is hard to predict, because vendor layers decide part of the calendar.

## 39.2 Tracking upstream and reducing local changes

The cost of a migration is proportional to what you changed. Measure it regularly:

```bash
# In the build directory: every append that acts on another layer
bitbake-layers show-appends

# Recipes that exist in more than one layer: copies are the expensive ones
bitbake-layers show-overlayed

# Upstream versions newer than yours (network access needed)
devtool check-upgrade-status acme-agent busybox
```

Then reduce the list. For each local change, take the first line that applies:

1. **Delete it.** Upstream fixed the problem, or nobody remembers the reason. A test build tells you.
2. **Configure instead of patching.** Many patches only change a default that `PACKAGECONFIG` or a configuration fragment controls.
3. **Send it upstream.** A patch with `Upstream-Status: Backport` disappears by itself at a later upgrade.
4. **Isolate it.** Use an append in your own layer instead of a copy of the recipe. A copy never receives the security fixes of the original.
5. **Keep it, and document it.** `Upstream-Status: Inappropriate` with a reason.

Two habits help. Name an append with a wildcard (`busybox_%.bbappend`) when it holds configuration, and with a version (`busybox_1.37%.bbappend`) when it holds a patch for this version. The build then fails at the right time. And build your layers against the `master` branch of OE-Core once a week in CI, without blocking anybody: you see each incompatible change when it arrives, not two years later.

## 39.3 Migration method: inventory, warnings, layer order, and validation

```mermaid
flowchart TD
    subgraph P1["Prepare"]
        direction LR
        A["1. Freeze a reference<br/>on the old release"] --> B["2. Clean it:<br/>zero warnings"]
        B --> C["3. Read every<br/>migration guide"]
        C --> D["4. Check vendor<br/>layers"]
    end
    subgraph P2["Port"]
        direction LR
        E["5. OE-Core and<br/>QEMU machine"] --> F["6. Add one layer:<br/>parse, then build"]
        F --> G{{"More<br/>layers?"}}
        G -->|"BSP, distro, applications"| F
    end
    subgraph P3["Prove"]
        direction LR
        H["7. Compare with<br/>the reference"] --> I["8. Test on hardware:<br/>update, rollback"]
        I --> J["9. Move CI, caches,<br/>and SDK, then ship"]
    end
    P1 --> P2
    P2 -->|no layer left| P3
```

*Figure D39.1. Migration process.*

**Freeze a reference.** Build the current product with `buildhistory`, and store the result, the test report, and the SBOM. Without this reference, you cannot answer the question "what else changed?".

**Clean before you move.** Warnings of the old release are often errors of the new one. Fix them where the build still works.

**Read all the guides.** From 5.0 to 6.0, there are four: 5.1, 5.2, 5.3, and 6.0. The guide of the target release only describes the changes since the previous one.

**Respect the order of the layers.** Start with OE-Core alone and a QEMU machine. This validates the host and the infrastructure. Then add the BSP layer, the distro, and the applications, one at a time. When something breaks, you know which layer to look at. Do not build before the parse is clean.

**Fix in the order of the messages.** The errors come in four waves:

| Wave | Detected by | Examples |
|---|---|---|
| Layer | The parse of `layer.conf` | `LAYERSERIES_COMPAT` |
| Configuration | The parse of the configuration, and the sanity checks | Renamed variables, removed classes, kickstart files |
| Recipe | The parse of the recipes, and the first tasks | `S`, missing `branch=`, removed image features, append without recipe |
| Behavior | Nobody | New defaults: init system, distro features, compiler warnings |

The fourth wave is the dangerous one. The build succeeds, and the product is different.

**Compare.** Run `buildhistory-diff` between the reference and the new build. Expect hundreds of version changes, and look for packages that appear or disappear, services that change, and files with new permissions. Explain each difference.

## 39.4 Case study: Scarthgap 5.0 to Wrynose 6.0

The base components move a long way:

| Component | 5.0 | 6.0 |
|---|---|---|
| GCC | 13 | 15 |
| glibc | 2.39 | 2.43 |
| Default `linux-yocto` | 6.6 | 6.18 |
| systemd | 255 | 259 |
| Python on the target | 3.12 | 3.14 |
| U-Boot | 2024.01 | 2026.01 |
| BusyBox | 1.36 | 1.37 |

GCC 15 alone breaks old C code: it uses the C23 standard by default, where an empty parameter list means "no parameters". Expect to patch or to upgrade some of your older components. As a temporary measure, add `CFLAGS += "-std=gnu17"` in the recipe.

**Changes that stop the build**

| In 5.0 | In 6.0 | Since |
|---|---|---|
| `LAYERSERIES_COMPAT_x = "scarthgap"` | `"wrynose"`, after the work is done | - |
| `S = "${WORKDIR}"` | `S = "${UNPACKDIR}"` | 5.1 |
| `${WORKDIR}/file` for a file of `SRC_URI` | `${UNPACKDIR}/file` | 5.1 |
| `S = "${WORKDIR}/git"` | Delete the line | 5.3 |
| `S = "${WORKDIR}/git/sub"` | `S = "${UNPACKDIR}/${BP}/sub"` | 5.3 |
| Git URL without `branch=` | Add `branch=`, or `nobranch=1` | 5.2 |
| `IMAGE_FEATURES += "debug-tweaks"` | List the features: `allow-empty-password`, `allow-root-login`, `empty-root-password`, `post-install-logging` | 5.2 |
| `DISTRO_FEATURES_BACKFILL_CONSIDERED` | `DISTRO_FEATURES_OPTED_OUT` | 6.0 |
| `${DISTRO_FEATURES_DEFAULT}` in `DISTRO_FEATURES` | Remove it: the defaults are added automatically | 6.0 |
| `VOLATILE_LOG_DIR = "no"` | Set `FILESYSTEM_PERMS_TABLES` without `files/fs-perms-volatile-log.txt` | 5.1 |
| `INHERIT += "cve-check"` | Fragment `core/yocto/sbom-cve-check` | 6.0 |
| `INHERIT += "create-spdx-2.2"` | `create-spdx` (SPDX 3.0), enabled by default | 6.0 |
| `.wks` files in `wic/` or `scripts/lib/wic/canned-wks/` | Move them to `files/wic/` | 6.0 |
| `KERNEL_IMAGETYPE = "fitImage"` | `kernel-fit-image` and a separate FIT recipe | 5.3 |
| `virtual/${TARGET_PREFIX}gcc` | `virtual/cross-cc` | 5.2 |
| A `.service` unit packaged only because another unit names it with `Also=` | List it in `SYSTEMD_SERVICE` or `FILES`. Otherwise, the `installed-vs-shipped` check fails | 5.2 |
| Recipes that use `pkg-config` without the class | `inherit pkgconfig` | 6.0 |
| `systemd` and `sysvinit` features together | Select one | 6.0 |
| `npm://` and `npmsw://` in `SRC_URI` | Vendored archive ([Chapter 16](../part-03-recipes-packaging/16-language-ecosystems.md)) | 6.0 |

The most frequent change is `WORKDIR`. Before 5.1, the sources were unpacked in the work directory itself, next to the logs and the sysroots. They now have a directory of their own, so that `do_unpack` can clean it. The change is mechanical, and `sed` does most of it:

```bash
# In your layer, under version control: review the diff afterwards
files=$(grep -rlE '\$\{WORKDIR\}' --include='*.bb' --include='*.bbappend' \
        --include='*.inc' --include='*.bbclass' .)

# 1. The default value of S is now correct for Git sources
sed -i '/^S = "${WORKDIR}\/git"$/d' $files
# 2. Local files only
sed -i 's/^S = "${WORKDIR}"$/S = "${UNPACKDIR}"/' $files
# 3. Subdirectories of a Git source, then the other values of S
sed -i 's/^S = "${WORKDIR}\/git\//S = "${UNPACKDIR}\/${BP}\//' $files
sed -i 's/^S = "${WORKDIR}\//S = "${UNPACKDIR}\//' $files

# 4. The remaining lines need a decision, one by one
grep -rn '\${WORKDIR}' $files
```

In step 4, a path to a file of `SRC_URI` becomes `${UNPACKDIR}`. A path to a generated file, or to a directory such as `${WORKDIR}/deploy`, stays. Patterns with `sed` that remove `${WORKDIR}` from generated files also stay.

**Changes that only print a warning.** Assignments without spaces (`FOO="bar"`) and the old form of `UBOOT_CONFIG` still work. Fix them now, because a later release can remove the old form. A layer that passed through 5.1 or later can also set `WIC_SECTOR_SIZE`, which is deprecated in 6.0. The variable does not exist in 5.0.

**Changes that say nothing.** Test these explicitly:

- **Default features.** In 5.0, an explicit `DISTRO_FEATURES = "..."` was almost the final list: only four backfill features were added. In 6.0, OE-Core adds all of `DISTRO_FEATURES_DEFAULTS`, including `x11`, `wayland`, `opengl`, `bluetooth`, and `ptest`. A headless product suddenly builds graphics support. Opt out by name, or with `"*"` to keep full control of the list.
- **Init system.** A distro that never set `INIT_MANAGER` used SysVinit in 5.0. In 6.0, OE-Core selects systemd. Set the variable, whatever your choice.
- **Persistent logs.** If you only delete `VOLATILE_LOG_DIR` to silence the error, `/var/log` becomes volatile, and the logs of the product disappear at each reboot. The replacement is:

```bitbake
# 6.0: keep the other default tables, leave out fs-perms-volatile-log.txt
FILESYSTEM_PERMS_TABLES = "files/fs-perms.txt files/fs-perms-volatile-tmp.txt"
```

- **Network names.** Predictable interface names now depend on the distro feature `pni-names`, and the `mac` policy is no longer forced. A script that expects a fixed name can fail after an update in the field.
- **Compiler flags of native tools.** `CFLAGS += "..."` in a recipe now also applies to its `native` and `nativesdk` variants.

**The field.** The devices jump from one release to the other in one update. Test this update itself: configuration files in `/etc` or in an overlay, databases, SSH host keys, user IDs, and the return to the old slot after new data was written ([Section 37.5](../part-08-security-compliance/37-ota-updates.md)).

**The surroundings.** Rebuild and distribute the SDK, move the CI hosts to a supported distribution, and start a new shared state cache. Install `bitbake-setup` or pin the separate repositories: nothing on the `poky` repository continues after 5.3.

[Lab 18](../../labs/lab-18-migration/README.md) applies this section to a small product layer.

## 39.5 Preview of the changes in Blacksail 6.1

6.1 is not an LTS, but its rules will be in the next one. Prepare your layers when it costs nothing:

| Change in 6.1 | What you can do on 6.0 |
|---|---|
| `LICENSE` is an SPDX expression, with the words `AND` and `OR` instead of the old operator signs. The old syntax gives a warning | Use exact SPDX identifiers now, and convert the operators after the move, with `scripts/contrib/convert-spdx-licenses.py` |
| Custom licenses need the prefix `LicenseRef-`; `CLOSED` is deprecated, and `PD` is refused | List the recipes that use them, and prepare real license texts |
| License exceptions use `WITH`. `INCOMPATIBLE_LICENSE` then also matches GPLv3 with an exception | Review the exceptions that your product relies on |
| `GROUPMEMS_PARAM` is replaced by `USERMOD_PARAM` | Find the recipes that inherit `useradd` and set it |
| `oe.utils.all_distro_features()` and `any_distro_features()` are removed | Use `bb.utils.contains()` and `bb.utils.contains_any()`, which exist in both releases |
| Python functions of several classes moved to the `oe` library | Avoid calls to functions of classes such as `kernel` and `utils` in your recipes |
| The npm fetchers return | Nothing. Keep the vendored archives until you have moved |

> **Next release (6.1):** Do not migrate a product to 6.1 only to prepare the next LTS. Its support ends in April 2027. A weekly CI build against `master` gives the same information.

## 39.6 Contributing upstream: mailing lists, `b4`, and review

A patch that you send upstream is a patch that you do not rebase at the next migration. The process uses e-mail, and it is short once configured.

1. **Work on `master`.** Clone the repository of the component, and fix the problem on its `master` branch. A stable branch only takes changes that are already there.
2. **Write one commit for one change.** The subject starts with the component, for example `busybox: fix build without shadow passwords`. The body explains the reason. End with your `Signed-off-by` line (`git commit -s`).
3. **Test.** Build the recipe for at least one QEMU machine, and run its `ptest` or the relevant `oe-selftest` case.
4. **Check the format.** `scripts/patchtest` in OE-Core runs the same checks as the mailing list.
5. **Send it.** The README of each layer gives the list. `git send-email` works, and so does `b4`, which also handles the cover letter, the versions, and the recipients:

   ```bash
   # In a clone of openembedded-core. The file .b4-config sets the mailing list
   b4 prep -n busybox-shadow -f origin/master    # Create the work branch
   # ... commit ...
   b4 prep --edit-cover
   b4 send --reflect                             # Send it to yourself first
   b4 send
   ```

6. **Answer the review.** Reply in the thread, change the commits, and send a new version. `b4` increments the version and records the previous one. No answer after about two weeks usually means that nobody noticed: send a polite reminder.
7. **Request the backport.** When the patch is in `master`, send it for the stable branch that you use. The subject prefix names the branch, for example `[wrynose][PATCH]`. The `.b4-config` file of that branch adds a prefix for you.

While you wait, carry the patch in your layer with `Upstream-Status: Submitted` and the link to the thread. Your migration inventory then shows it as a change that will disappear.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| `Layer ... is not compatible with the core layer` | `LAYERSERIES_COMPAT` | Update your layers. For a vendor layer, use its new branch |
| `Variable ... has been renamed to ...` | Obsolete variable | Follow the message, then check the new semantics in the guide |
| `Recipes that set S = "${WORKDIR}/git" ... should remove that assignment` | Change of `S` in 5.3 | Delete the line |
| `cannot stat '.../acme.service'` in `do_install` | `${WORKDIR}` used for a local file | Use `${UNPACKDIR}` |
| `No recipes in default available for: ...bbappend` | The version in the append name no longer exists | Rename it, and check that its content is still valid |
| `Nothing PROVIDES` your image, although the parse is clean | A removed image feature such as `debug-tweaks`. BitBake skips the recipe without a message | Read the reason below the error, and list the valid features |
| The image is larger, and contains graphics libraries | New default distro features | `DISTRO_FEATURES_OPTED_OUT` |
| The device works, but its logs are lost | `VOLATILE_LOG_DIR` deleted without replacement | Set `FILESYSTEM_PERMS_TABLES` |
| The migration never ends | All layers changed at the same time | Restart from OE-Core, and add one layer at a time |

## Summary

- Decide the date of each LTS change when the product starts. Two LTS releases overlap for two years: work in this window.
- Every local change is future work. Delete it, configure it, send it upstream, or isolate it.
- Migrate layer by layer: parse first, then build, then compare with a frozen reference.
- The errors are the easy part. New defaults change the product without a message.

Practice with [Lab 18](../../labs/lab-18-migration/README.md).

## Review questions

1. A product on 5.0 must be supported until 2031. Propose two migration plans, with dates, and compare their risks.
2. Why must you read four migration guides to go from 5.0 to 6.0?
3. A distro sets `DISTRO_FEATURES = "ipv4 seccomp"` in 5.0. What is the effect of the same line in 6.0, and how do you get the old result?
4. Which `${WORKDIR}` references must not be converted to `${UNPACKDIR}`? Give two examples.
5. The migrated image builds and boots. Name three checks that you still do before the first field test, and the change that each one detects.
6. Why does the stable maintainer refuse a fix that you send only for the `wrynose` branch?
