#!/bin/sh
# Lab 7: check that the fix is a clean patch in the lab layer and that devtool has finished.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

status=0
log=$(mktemp)
trap 'rm -f "$log"' EXIT

pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; status=1; }

if ls workspace/appends/training-hello_*.bbappend >/dev/null 2>&1; then
    fail "training-hello is still in the devtool workspace"
else
    pass "training-hello is no longer in the workspace"
fi

patches=$(bitbake-getvar -q --value -r training-hello SRC_URI | tr ' ' '\n' |
          sed -n 's,^file://\([^;]*\.patch\).*,\1,p')
if [ -z "$patches" ]; then
    echo "FAIL: training-hello has no patch in SRC_URI"
    exit 1
fi

paths=$(bitbake-getvar -q --value -r training-hello FILESPATH | tr ':' ' ')
for name in $patches; do
    file=
    for dir in $paths; do
        if [ -f "$dir/$name" ]; then file=$dir/$name; break; fi
    done
    case $file in
        "") fail "$name: file not found"; continue ;;
        */meta-training/*) fail "$name is in the shared layer, use your own layer" ;;
        *) pass "$name is in $(dirname "$file")" ;;
    esac
    if grep -Eq '^Upstream-Status: (Pending|Submitted|Denied|Inappropriate|Backport|Inactive-Upstream)( .+)?$' "$file"; then
        pass "$name has a valid Upstream-Status"
    else
        fail "$name has no valid Upstream-Status"
    fi
    if grep -q '^Signed-off-by: ' "$file"; then
        pass "$name is signed off"
    else
        fail "$name has no Signed-off-by line"
    fi
done

if bitbake training-hello >"$log" 2>&1 && ! grep -q '^ERROR' "$log"; then
    pass "training-hello builds, and the QA checks accept the patch"
else
    grep '^ERROR' "$log" | head -5
    fail "training-hello does not build"
fi
exit $status
