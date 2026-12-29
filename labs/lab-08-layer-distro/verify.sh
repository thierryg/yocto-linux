#!/bin/sh
# Lab 8: check the meta-acme layer and the acme distro.
# Run it in the build directory, with the build environment loaded:
#   verify.sh /path/to/meta-acme
# The check uses a temporary build directory and does not change yours.
set -eu

[ -n "${BUILDDIR:-}" ] || { echo "FAIL: load the build environment first"; exit 1; }
layer=$(readlink -f "${1:?usage: verify.sh /path/to/meta-acme}")
[ -f "$layer/conf/layer.conf" ] || { echo "FAIL: $layer is not a layer"; exit 1; }

core=$(cd "$BUILDDIR" && bitbake-getvar --value COREBASE | tail -n 1)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir "$work/conf"
cat > "$work/conf/bblayers.conf" <<END
LCONF_VERSION = "7"
BBPATH = "\${TOPDIR}"
BBFILES ?= ""
BBLAYERS ?= "$core/meta"
END
echo 'MACHINE ??= "qemuarm64"' > "$work/conf/local.conf"
BUILDDIR=$work
BBPATH=$work
export BUILDDIR BBPATH
cd "$work"
status=0

# 1. The layer follows the rules, and does not change the signatures of others.
if yocto-check-layer "$layer" > "$work/check.log" 2>&1; then
    echo "PASS: yocto-check-layer accepts $(basename "$layer")"
else
    echo "FAIL: yocto-check-layer rejects $(basename "$layer")"
    grep -E 'FAIL|ERROR|AssertionError' "$work/check.log" | head -n 20
    status=1
fi

# 2. The distro parses, and gives the expected values.
echo "BBLAYERS += \"$layer\"" >> "$work/conf/bblayers.conf"
if ! DISTRO=acme bitbake -e > "$work/env" 2> "$work/env.err"; then
    echo "FAIL: the distro acme does not parse"
    cat "$work/env.err"
    exit 1
fi
features=$(sed -n 's/^DISTRO_FEATURES="\(.*\)"$/ \1 /p' "$work/env")
for feature in systemd seccomp; do
    case "$features" in
    *" $feature "*) echo "PASS: $feature is in DISTRO_FEATURES" ;;
    *) echo "FAIL: $feature is missing from DISTRO_FEATURES"; status=1 ;;
    esac
done
for feature in x11 wayland bluetooth; do
    case "$features" in
    *" $feature "*) echo "FAIL: $feature is still in DISTRO_FEATURES"; status=1 ;;
    *) echo "PASS: $feature is not in DISTRO_FEATURES" ;;
    esac
done
if grep -q '^DISTRO_NAME="ACME Linux"$' "$work/env"; then
    echo "PASS: DISTRO_NAME is ACME Linux"
else
    echo "FAIL: DISTRO_NAME is not ACME Linux"
    status=1
fi

exit $status
