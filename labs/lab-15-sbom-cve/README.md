# Lab 15. SBOM and CVE triage

The application team vendored a small JSON library three years ago. The CVE report says nothing about it. You find out why, sort the vulnerabilities, fix two of them, and justify the others in the metadata.

| | |
|---|---|
| **Chapter** | [Chapter 33](../../book/part-08-security-compliance/33-sbom.md) and [Chapter 34](../../book/part-08-security-compliance/34-vulnerability-management.md) |
| **Machine** | `qemuarm64` |
| **Prerequisites** | [Lab 1](../lab-01-first-build/README.md), the layer `meta-training`, and 25 GB of free disk space |
| **Result** | Triaged CVE report of the image, with a reason for each open or ignored CVE |

All commands run in the build directory, with the build environment loaded. `$LABS` is the path to the `labs/` folder of this course.

> **Note:** The CVE databases change every day. Your report can contain CVEs that did not exist when this lab was written (December 2026). Treat them with the same method: that is the exercise.

## Step 1. Add the library and the scanner

```bash
export LABS=/path/to/labs
bitbake-layers show-layers | grep -q meta-training || \
    bitbake-layers add-layer $LABS/meta-training
cp -r $LABS/lab-15-sbom-cve/starter/training-cjson \
    $LABS/meta-training/recipes-training/
cat >> conf/local.conf <<'EOF'
# Lab 15
IMAGE_INSTALL:append = " training-cjson"
BB_GIT_SHALLOW = "1"
EOF
bitbake-config-build enable-fragment core/yocto/sbom-cve-check
```

`BB_GIT_SHALLOW` avoids the complete history of the two CVE databases, which is several gigabytes. Even so, the unpacked databases measured 9.3 GB in `tmp/deploy/sbom-cve-check/`, with 0.9 GB of downloads.

> **Warning:** Do not start the build yet. The fragment sets `SPDX_INCLUDE_VEX = "all"`, which changes the task `do_create_spdx` of **every** recipe. This task needs the sources, so BitBake fetches, unpacks, and patches them all again. The fragment also asks for the compiled source files of the kernel, and this compiles the kernel.

See the cost first, with a dry run:

```bash
bitbake -n training-image | tee dry-run.log | grep -E 'Sstate summary|Tasks Summary'
grep -c ':do_unpack)' dry-run.log
grep 'linux-yocto.*:do_compile)' dry-run.log
```

On the reference setup, `training-image` was already built. The dry run still listed 354 `do_unpack` tasks and the compilation of `linux-yocto`. The real build was stopped before its end, after it had used more than 18 GB of additional disk space with `rm_work` enabled. The complete need is higher, and was not measured.

The lab does not need this data. Go back to the default SBOM content, in `conf/local.conf`:

```bitbake
SPDX_INCLUDE_VEX:forcevariable = "current"
SPDX_INCLUDE_COMPILED_SOURCES:pn-linux-yocto:forcevariable = "0"
```

`current` leaves out one kind of entry: the CVEs that upstream fixed before your version. The patches and the decisions of your recipes stay. Repeat the dry run: only the library, the scanner, the databases, and the image remain. Then build:

```bash
bitbake training-image
```

**Question 1.** Which new files are in `tmp/deploy/images/qemuarm64/`? Which one would you give to a customer, and which one stays in the company?

## Step 2. Read the SBOM

```bash
cd tmp/deploy/images/qemuarm64
python3 - <<'EOF'
import json
graph = json.load(open("training-image-qemuarm64.rootfs.spdx.json"))["@graph"]
for e in graph:
    if e.get("type") == "software_Package" and "cjson" in e.get("name", ""):
        print(e["software_primaryPurpose"], e["name"], e.get("software_packageVersion"), e.get("software_packageUrl"))
        for x in e.get("externalIdentifier", []):
            print("   ", x["externalIdentifierType"], x["identifier"])
EOF
cd -
```

**Question 2.** The recipe and its binary package are two elements with different names. How do you tell them apart, and who changed the name? Which CPE does OE-Core derive for the recipe, and from which variable?

## Step 3. Find the false negative

List the CVEs that the scanner found for the library:

```bash
python3 - <<'EOF'
import json
report = json.load(open("tmp/deploy/images/qemuarm64/"
                        "training-image-qemuarm64.rootfs.sbom-cve-check.yocto.json"))
for p in report["package"]:
    if p["name"] == "training-cjson":
        print(p["name"], p["version"], len(p.get("issue", [])), "CVEs")
        for i in p.get("issue", []):
            print("  ", i["id"], i["status"], i.get("detail", ""))
EOF
```

The library is version 1.7.17 of [cJSON](https://github.com/DaveGamble/cJSON). Search "cJSON" on the [NVD site](https://nvd.nist.gov/vuln/search) and compare.

**Question 3.** Why is the report empty? Which vendor and product names do the CVE records use?

Correct the recipe with `CVE_PRODUCT`, build the image again, and repeat the listing.

**Question 4.** How many CVEs are open now? Which command could find other recipes with the same problem in your image?

## Step 4. Triage

Copy the empty table, and fill in one line for each CVE:

```bash
cp $LABS/lab-15-sbom-cve/starter/triage.csv .
```

For each CVE, answer in this order:

1. Which function and which file contain the flaw? Read the CVE record and the upstream commit.
2. Does the recipe compile this file? Look at `do_compile`.
3. Can data from outside reach the function?
4. Is there an upstream fix, and in which release?

**Question 5.** Which CVEs does the recipe not compile at all? Which ones need a patch? Is there one without a fix?

## Step 5. Fix and justify

Change the recipe:

- Backport the fixes of CVE-2023-53154 and CVE-2024-31755 as patch files. Use the upstream commits, and add the `CVE:` and `Upstream-Status:` tags. `devtool modify` and `git cherry-pick` do most of the work ([Lab 7](../lab-07-devtool-patch/README.md)).
- Set `CVE_STATUS` for the CVEs in code that is not compiled. Use a group.
- Set a status that stays visible for the CVE that has no fix.

Build the image again, and check the report.

**Question 6.** Upgrading to the last 1.7.x release fixes the same two CVEs. When do you prefer the backport, and when the upgrade?

**Question 7.** Someone adds `cJSON_Utils.c` to `do_compile` next year. What happens to your `CVE_STATUS` lines? How could the recipe protect itself?

## Check your work

```bash
$LABS/lab-15-sbom-cve/verify.sh
```

The script checks that the image has an SBOM and a report, that the two backports are recorded, and that every open or ignored CVE of the library has a reason. It does not judge the quality of the reason: compare with the [solution](solution/README.md).

## Clean up

```bash
rm -r "$LABS/meta-training/recipes-training/training-cjson"
bitbake-config-build disable-fragment core/yocto/sbom-cve-check
rm -r tmp/deploy/sbom-cve-check
```

Remove the lines of Lab 15 from `conf/local.conf`.
