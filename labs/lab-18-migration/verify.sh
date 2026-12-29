#!/bin/sh
# Lab 18: check the migrated layer meta-acme.
# Run it in the build directory, with the build environment loaded and the layer added.
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

status=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; status=1; }

log=$(mktemp)
trap 'rm -f "$log"' EXIT

# 1. The layer is in use, with its distro
if ! bitbake-layers show-layers 2>/dev/null | grep -q '^meta-acme '; then
    echo "FAIL: the layer meta-acme is not in bblayers.conf"
    exit 1
fi
if [ "$(bitbake-getvar --value DISTRO 2>/dev/null | tail -n 1)" = "acme" ]; then
    pass "the layer and its distro are in use"
else
    fail "DISTRO is not 'acme'"
fi
layer=$(bitbake-layers show-layers 2>/dev/null | awk '$1 == "meta-acme" {print $2}')

# 2. Parse without error and without warning from the layer. Touching the files forces BitBake to parse them again.
touch "$layer"/recipes-*/*/*.bb "$layer"/recipes-*/*/*.bbappend "$layer"/conf/distro/*.conf
if bitbake -p >"$log" 2>&1; then
    pass "the layer parses"
else
    fail "the parse has errors:"
    grep '^ERROR' "$log" | head -n 5
fi
if grep '^WARNING' "$log" | grep -q "$layer"; then
    fail "the layer still causes warnings:"
    grep '^WARNING' "$log" | grep "$layer" | head -n 5
else
    pass "no warning from the layer"
fi

# 3. No obsolete construct left
if grep -rn --include='*.bb' --include='*.bbappend' --include='*.conf' \
    -e '^S = "${WORKDIR}' -e '${WORKDIR}/acme' -e 'debug-tweaks' -e 'BACKFILL' "$layer"; then
    fail "obsolete constructs remain in the lines above"
else
    pass "no obsolete construct"
fi

# 4. The silent change: features that OE-Core 6.0 adds by default
features=$(bitbake-getvar --value DISTRO_FEATURES 2>/dev/null | tail -n 1)
extra=""
for feature in x11 wayland opengl vulkan bluetooth pulseaudio; do
    case " $features " in *" $feature "*) extra="$extra $feature" ;; esac
done
if [ -n "$extra" ]; then
    fail "unwanted distro features:$extra"
else
    pass "no unwanted distro feature"
fi

# 5. The recipes build
if bitbake acme-status serialcheck >"$log" 2>&1; then
    pass "acme-status and serialcheck build"
else
    fail "a recipe does not build:"
    grep '^ERROR' "$log" | head -n 5
fi

exit $status
