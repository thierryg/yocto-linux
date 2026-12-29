#!/bin/sh
# Lab 15: check the CVE report of training-image after the triage.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v bitbake-getvar >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

deploy=$(bitbake-getvar --value DEPLOY_DIR_IMAGE | tail -n 1)
machine=$(bitbake-getvar --value MACHINE | tail -n 1)
base="$deploy/training-image-$machine.rootfs"

for file in "$base.spdx.json" "$base.sbom-cve-check.yocto.json"; do
    [ -e "$file" ] || { echo "FAIL: $file is missing: enable the fragment and build training-image"; exit 1; }
done
echo "PASS: the SBOM and the CVE report exist"

python3 -I - "$base.spdx.json" "$base.sbom-cve-check.yocto.json" <<'PY'
import json
import sys

failures = 0


def check(ok, text):
    global failures
    print(("PASS: " if ok else "FAIL: ") + text)
    failures += not ok


with open(sys.argv[1], encoding="utf-8") as f:
    names = {e.get("name") for e in json.load(f)["@graph"] if e.get("type") == "software_Package"}
check("training-cjson" in names, "training-cjson is in the SBOM")

with open(sys.argv[2], encoding="utf-8") as f:
    packages = [p for p in json.load(f)["package"] if p["name"] == "training-cjson"]
issues = {i["id"]: i for p in packages for i in p.get("issue", [])}
check(bool(issues), "the scanner matches training-cjson with CVE records (%d)" % len(issues))

for cve in ("CVE-2023-53154", "CVE-2024-31755"):
    check(issues.get(cve, {}).get("status") == "Patched", cve + " is patched")

bare = sorted(
    cve for cve, i in issues.items()
    if i["status"] != "Patched" and not (i.get("description") or "").strip()
)
check(not bare, "every open or ignored CVE has a justification" + (": missing for " + ", ".join(bare) if bare else ""))
sys.exit(1 if failures else 0)
PY
