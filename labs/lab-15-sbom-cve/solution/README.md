# Lab 15. Solution

## Answers

**Question 1.** The image has an SBOM (`.rootfs.spdx.json`), a CVE report in JSON (`.rootfs.sbom-cve-check.yocto.json`), and an SBOM with the scan results added (`.rootfs.sbom-cve-check.spdx.json`). The first one describes the release and does not change, so it can go to a customer. The reports describe your open problems on one day. They stay in the company, or leave it only under an agreement.

**Question 2.** The recipe `training-cjson` has the purpose `specification`, and the binary package `libtraining-cjson1` has the purpose `install`. OE-Core renames a library package after the soname of its library (`debian.bbclass`). A search for the recipe name in a list of packages therefore finds nothing: follow the `generates` relationship. The CPE contains the product `training-cjson` with any vendor, because the default value of `CVE_PRODUCT` is `${BPN}`.

**Question 3.** The scanner searches for a product called `training-cjson`, and no CVE record uses this name. The records use `davegamble:cjson` or `cjson_project:cjson`, depending on the record.

**Question 4.** All the CVEs that affect version 1.7.17 are now `Unpatched`. The number depends on the day: there were eight in December 2026, out of 19 records that match the product. To find other candidates, list the packages of the report without any issue, and check the product name of the ones that parse external data. A component that never had a CVE is suspect.

**Question 5.** See [`triage.csv`](triage.csv). CVE-2025-57052, CVE-2026-29036, CVE-2026-67215, CVE-2026-67217, and CVE-2026-87933 are reached through `cJSON_Utils.c`, which the recipe does not compile. CVE-2023-53154 and CVE-2024-31755 are in `cJSON.c`, and version 1.7.18 fixes both. CVE-2026-67216 is in `cJSON_Compare()`. It had no fix in a release when the lab was written.

**Question 6.** The upgrade is better by default: upstream tested it, and it needs no maintenance. Take the backport when the release is frozen, when the new version changes the interface or the behavior, or when the fix must leave today.

**Question 7.** The status stays `not-applicable-config`, so the report hides five real vulnerabilities. The recipe can derive both the source list and the status from one `PACKAGECONFIG` option, with `bb.utils.contains()` in the value of `CVE_STATUS`. OE-Core does this in the `curl` and `openssh` recipes.

## The recipe

[`training-cjson_1.7.17.bb`](training-cjson/training-cjson_1.7.17.bb) contains the complete solution, with the two patches in [`files/`](training-cjson/files/). The lines that matter:

```bitbake
CVE_PRODUCT = "davegamble:cjson cjson_project:cjson"

CVE_STATUS_GROUPS = "CVE_STATUS_NO_UTILS"
CVE_STATUS_NO_UTILS[status] = "not-applicable-config: the flaw is in cJSON_Utils.c, which this recipe does not build"

CVE_STATUS[CVE-2026-67216] = "vulnerable-investigating: cJSON_Compare() is exported, no product code calls it, no upstream fix yet"
```

The last CVE is not `Ignored`, although no program calls the function today. The library exports it, so the next application can use it. It stays `Unpatched` until a fix exists.
