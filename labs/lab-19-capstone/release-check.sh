#!/bin/sh
# Lab 19: collect the files of a release and check them.
# usage: release-check.sh <output-directory>
# Run it in the build directory, with the build environment loaded, after
# "bitbake acme-gateway-image acme-gateway-bundle".
set -u

out=${1:?usage: release-check.sh <output-directory>}
image=acme-gateway-image
status=0

pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; status=1; }

get() { bitbake-getvar -q --value -r "$image" "$1" 2>/dev/null | tail -n 1; }
deploy=$(get DEPLOY_DIR_IMAGE)
machine=$(get MACHINE)
release=$(get ACME_RELEASE)
[ -d "$deploy" ] || { echo "FAIL: no deploy directory: build the image first"; exit 1; }
mkdir -p "$out"

# collect <description> <file>
collect() {
    if [ -f "$2" ]; then
        cp -L "$2" "$out/" && pass "$1"
    else
        fail "$1: $2 is missing"
    fi
}
base="$deploy/$image-$machine.rootfs"
collect "disk image" "$base.wic.zst"
collect "block map" "$base.wic.bmap"
collect "package manifest" "$base.manifest"
collect "SBOM" "$base.spdx.json"
collect "update bundle" "$deploy/acme-gateway-bundle-$machine.raucb"
collect "CVE report" "$base.sbom-cve-check.yocto.json"

case $release in
    ''|*-dev) fail "release number: '$release' is a development version" ;;
    *) pass "release number $release" ;;
esac

manifest="$out/$image-$machine.rootfs.manifest"
for package in dropbear openssh-sshd strace gdb gdbserver; do
    if grep -q "^$package " "$manifest" 2>/dev/null; then
        fail "production image contains $package"
    fi
done
for feature in empty-root-password allow-empty-password allow-root-login; do
    case " $(get IMAGE_FEATURES) " in
        *" $feature "*) fail "production image has the feature $feature" ;;
    esac
done
[ $status -eq 0 ] && pass "no development package or feature"

bitbake-layers show-layers > "$out/layers.txt" 2>/dev/null
for layer in $(get BBLAYERS); do
    printf '%s %s %s\n' "$(basename "$layer")" \
        "$(git -C "$layer" rev-parse HEAD 2>/dev/null || echo 'not-in-git')" \
        "$(git -C "$layer" status --porcelain 2>/dev/null | wc -l)"
done > "$out/revisions.txt"
if grep -q -e 'not-in-git' -e ' [1-9][0-9]*$' "$out/revisions.txt"; then
    fail "every layer must be a clean Git checkout, see revisions.txt"
else
    pass "layer revisions recorded"
fi

(cd "$out" && rm -f SHA256SUMS && sha256sum -- * > ../SHA256SUMS.tmp && mv ../SHA256SUMS.tmp SHA256SUMS)
echo "Release files are in $out"
exit $status
