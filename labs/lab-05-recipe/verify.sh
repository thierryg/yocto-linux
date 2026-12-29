#!/bin/sh
# Lab 5: check the package of boardinfo, and optionally the program on a running target.
# Run it in the build directory, with the build environment loaded:
#   verify.sh                              check the package only
#   verify.sh -p 2222 root@localhost       also run the program over SSH (ssh arguments)
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

status=0
log=$(mktemp)
trap 'rm -f "$log"' EXIT

pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; status=1; }

if ! bitbake boardinfo >"$log" 2>&1; then
    grep '^ERROR' "$log" | head -5
    echo "FAIL: boardinfo does not build"
    exit 1
fi
if grep -Eq '^(WARNING|ERROR): .*boardinfo' "$log"; then
    fail "the build of boardinfo prints warnings"
else
    pass "boardinfo builds without warnings"
fi

files=$(oe-pkgdata-util list-pkg-files boardinfo)
for path in /usr/bin/boardinfo /etc/boardinfo.conf; do
    if echo "$files" | grep -q "[[:space:]]$path\$"; then
        pass "the package contains $path"
    else
        fail "the package does not contain $path"
    fi
done

if oe-pkgdata-util read-value RDEPENDS boardinfo | grep -q 'json-c'; then
    pass "the dependency on json-c was found automatically"
else
    fail "no runtime dependency on json-c: is the json feature enabled?"
fi

if oe-pkgdata-util read-value CONFFILES boardinfo | grep -q '/etc/boardinfo.conf'; then
    pass "boardinfo.conf is a configuration file"
else
    fail "boardinfo.conf is not in CONFFILES"
fi

if [ $# -gt 0 ]; then
    if ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
           "$@" boardinfo --json | grep -q '"machine":"aarch64"'; then
        pass "boardinfo runs on the target"
    else
        fail "boardinfo --json does not work on the target"
    fi
fi
exit $status
