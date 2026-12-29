# Lab 1. Solution

The numbers come from a build of the `wrynose` branch in December 2026, on 10 processor threads with a filled cache. Yours differ, but the proportions stay.

## Answers

**Question 1.** BitBake runs each task without network access, so that only `do_fetch` can download. It creates a network namespace for this, and a normal user can only create one inside a user namespace.

**Question 2.** The tool creates the setup and the common files:

| Path in `bitbake-builds/` | Content |
|---|---|
| `oe-nodistro-wrynose/layers/` | Clones of `bitbake`, `openembedded-core`, and `yocto-docs` |
| `oe-nodistro-wrynose/build/` | Build directory, with `init-build-env` and `conf/` |
| `oe-nodistro-wrynose/config/` | Git repository with the configuration and the exact source revisions |
| `site.conf` | Common settings, linked into each `build/conf/` |
| `.bitbake-setup-downloads/`, `.sstate-cache/` | Caches, common to all setups |

The caches are hidden directories: use `ls -a`.

**Question 3.** In `conf/toolcfg.conf`. The variable `OE_FRAGMENTS` lists the fragments, and its entry `machine/qemuarm64` sets `MACHINE`:

```bitbake
OE_FRAGMENTS += "machine/qemuarm64 core/yocto/sstate-mirror-cdn core/yocto/root-login-with-empty-password"
```

**Question 4.** With an empty local cache, `Local` is 0 and `Mirrors` is high. The match depends on the state of the public cache. A line from a filled cache:

```text
Sstate summary: Wanted 2751 Local 2743 Mirrors 1 Missed 7 Current 0 (99% match, 0% complete)
```

**Question 5.** Nearly all of them:

```text
NOTE: Tasks Summary: Attempted 5454 tasks of which 5450 didn't need to be rerun and all succeeded.
```

BitBake calculates the signature of each task from its inputs, and finds a stamp with the same signature in `tmp/stamps/`. In our build, only four tasks ran again.

**Question 6.** systemd. The build uses no distro (`nodistro`), so the default of OE-Core applies. Trace it with `bitbake-getvar INIT_MANAGER`: the value comes from `meta/conf/distro/defaultsetup.conf`. In 5.0, the same image used SysVinit.

**Question 7.** `df -h /` on the target gives the size: 139 MB, of which 99 MB are used. The compressed file `core-image-minimal-qemuarm64.rootfs.ext4.zst` has about 36 MB, and the `.manifest` file has one line for each package:

```bash
ls -lhL tmp/deploy/images/qemuarm64/*.ext4.zst
wc -l < tmp/deploy/images/qemuarm64/core-image-minimal-qemuarm64.rootfs.manifest    # 95
```

**Question 8.** No, if `busybox` came from shared state. The work directory exists, and its `temp/` has the logs of the `_setscene` tasks only. BitBake restored the packages, so it never needed the sources.

**Question 9.** `make` runs with a cross compiler: `aarch64-oe-linux-gcc -mcpu=cortex-a57+crc ... --sysroot=.../recipe-sysroot`. BitBake first ran all the tasks before `do_compile`, because the sources were missing. Run `bitbake -c clean busybox` to return to a normal state after a forced task.

**Question 10.** About three minutes in our case, and the same for the first build, which had a filled cache. Without any cache, the first build takes hours. Tasks that shared state does not store ran for real, mainly `do_rootfs` and the image tasks. `tmp/` had 8 GB, and nothing in it was worth a backup.
