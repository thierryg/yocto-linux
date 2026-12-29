#!/bin/sh
# Lab 6: check that two recipes share the class and that their packages are complete.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

status=0
log=$(mktemp)
trap 'rm -f "$log"' EXIT

pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; status=1; }

if ! bitbake training-heartbeat training-diskwatch >"$log" 2>&1; then
    grep '^ERROR' "$log" | head -5
    echo "FAIL: the recipes do not build"
    exit 1
fi
pass "both recipes build"

for recipe in training-heartbeat training-diskwatch; do
    file=$(bitbake-getvar -q --value -r "$recipe" FILE)
    if ! grep -Eq '^inherit.*[[:space:]]training-service' "$file"; then
        fail "$recipe does not inherit training-service"
    elif grep -Eq 'SYSTEMD_SERVICE|CONFFILES|systemd_system_unitdir' "$file"; then
        fail "$recipe still contains code that belongs to the class"
    else
        pass "$recipe uses the class"
    fi

    unit=$(oe-pkgdata-util list-pkg-files "$recipe" | grep -c "/system/$recipe.service\$" || true)
    if [ "$unit" -eq 1 ]; then
        pass "$recipe contains its unit"
    else
        fail "$recipe does not contain $recipe.service"
    fi

    if oe-pkgdata-util list-pkg-files "$recipe-settings" 2>/dev/null | grep -q "/etc/default/$recipe\$"; then
        pass "$recipe-settings contains the settings file"
    else
        fail "$recipe-settings does not contain /etc/default/$recipe"
    fi

    if oe-pkgdata-util read-value RRECOMMENDS "$recipe" | grep -q "$recipe-settings"; then
        pass "$recipe recommends $recipe-settings"
    else
        fail "$recipe does not recommend $recipe-settings"
    fi
done
exit $status
