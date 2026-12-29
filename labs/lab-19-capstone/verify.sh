#!/bin/sh
# Lab 19: check the configuration of the product.
# Run it in the build directory, with the build environment loaded.
set -u

status=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; status=1; }
get() { bitbake-getvar -q --value -r "$1" "$2" 2>/dev/null | tail -n 1; }

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

[ "$(get acme-gateway-image DISTRO)" = acme-gateway ] &&
    pass "R1: distro" || fail "R1: DISTRO is not acme-gateway"

case " $(get acme-gateway-image DISTRO_FEATURES) " in
    *" rauc "*) pass "R5: rauc is a distro feature" ;;
    *) fail "R5: rauc is not in DISTRO_FEATURES" ;;
esac

features=" $(get acme-gateway-image IMAGE_FEATURES) "
case $features in
    *" read-only-rootfs "*) pass "R3: read-only root file system" ;;
    *) fail "R3: read-only-rootfs is missing" ;;
esac
case $features in
    *password*|*ssh-server*|*allow-root-login*) fail "R9: development feature in the production image" ;;
    *) pass "R9: no development feature" ;;
esac

# A .wks.in template is expanded only when the image is built: read the template.
wks=$(get acme-gateway-image WKS_TEMPLATE_PATH)
[ -f "$wks" ] || wks=$(get acme-gateway-image WKS_FULL_PATH)
slots=$(grep -c -- '--part-name rootfs_' "$wks" 2>/dev/null)
[ "$slots" = 2 ] && pass "R4: two slots" || fail "R4: expected two slots in $wks"

key=$(get acme-gateway-bundle RAUC_KEY_FILE)
inside=no
for layer in $(get acme-gateway-image BBLAYERS); do
    case $key in "$layer"/*) inside=yes ;; esac
done
[ -n "$key" ] && [ $inside = no ] && pass "R6: the signing key is outside the layers" ||
    fail "R6: signing key: '$key'"

if bitbake -n acme-gateway-image acme-gateway-bundle >/dev/null 2>&1; then
    pass "the image and the bundle can be built"
else
    fail "bitbake -n reports an error"
fi
exit $status
