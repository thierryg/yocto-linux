# Lab 18. Migrate a layer from 5.0 to 6.0

The layer `meta-acme` builds a small gateway image with Scarthgap 5.0. You migrate it to Wrynose 6.0: first the changes that stop the build, then the ones that nobody reports.

| | |
|---|---|
| **Chapter** | [Chapter 39](../../book/part-09-production-maintenance/39-maintenance-migration.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md): a build directory for 6.0 with the shared state mirror |
| **Result** | Layer builds without deprecation warnings |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

## Step 1. Inventory

Copy the layer outside the course, and put it under version control:

```bash
export LAYER=$HOME/yocto/meta-acme
cp -r $LABS/lab-18-migration/starter/meta-acme $LAYER
git -C $LAYER init -q
git -C $LAYER add . && git -C $LAYER commit -qm "meta-acme for Scarthgap"
```

Read all the files: the layer is small. Search for the constructs of the table in [Section 39.4](../../book/part-09-production-maintenance/39-maintenance-migration.md#394-case-study-scarthgap-50-to-wrynose-60).

**Question 1.** Make a list of what you expect to change, before you run anything. For each item, say if the build will stop, warn, or stay silent.

## Step 2. Accept the layer

```bash
bitbake-layers add-layer $LAYER
```

The command fails. Create a branch named `wrynose` in the layer, declare the new series in `conf/layer.conf`, and add the layer again.

**Question 2.** The error disappears after a change of one word. What did this change prove?

## Step 3. Reach a clean parse

Select the distro of the product, then parse:

```bash
echo 'DISTRO = "acme"' >> conf/local.conf
bitbake -p
```

Fix one message at a time, and make one commit for each. Repeat until the parse gives no error **and** no warning.

**Question 3.** In which order did the messages appear? Why did BitBake not report all of them at once?

**Question 4.** The class `cve-check` no longer exists. What replaces it, and why is the distro file not the right place to enable the replacement?

## Step 4. Build what parses

A clean parse is not the end:

```bash
bitbake acme-status
bitbake serialcheck
bitbake -n acme-image
```

**Question 5.** Which task of each recipe fails? Why could the parser not find these two problems?

**Question 6.** The third command says `Nothing PROVIDES 'acme-image'`, although the file exists. Read the lines below this error. Why did `bitbake -p` say nothing?

Search for the other `${WORKDIR}` references in the layer, and decide for each of them.

## Step 5. Find the silent changes

The 5.0 team left this note: *"Effective `DISTRO_FEATURES` of release 1.4: `acl ext2 ipv4 ipv6 ldconfig pci seccomp systemd usbhost usrmerge vfat xattr`."* Compare with your migrated layer:

```bash
bitbake-getvar --value DISTRO_FEATURES | tail -n 1 | tr ' ' '\n' | sort
```

**Question 7.** Which features were added? Which ones does a gateway without display need?

Correct the distro so that the product gets the features that it asks for, and nothing else.

**Question 8.** `ptest` and `multiarch` were not in the 5.0 list either. Give one reason to keep them, and one reason to remove them.

**Question 9.** The distro sets `INIT_MANAGER`. What would have happened without this line?

## Step 6. Build and boot the image

```bash
bitbake acme-image
runqemu acme-image ext4 nographic slirp
```

On the target, check that the product works:

```bash
systemctl status acme-status
journalctl -u acme-status
telnet                      # Must not exist
```

> **Note:** The first build of the image compiles more than usual, because the features of the distro differ from those of the public cache. `bitbake -n acme-image` shows how much.

**Question 10.** You now have an image that boots. Which three comparisons with release 1.4 do you still make before a field test?

## Check your work

```bash
$LABS/lab-18-migration/verify.sh
```

## Clean up

```bash
bitbake-layers remove-layer meta-acme
sed -i '/^DISTRO = "acme"$/d' conf/local.conf
```

Keep your Git history: compare your commits with [the solution](solution/README.md).
