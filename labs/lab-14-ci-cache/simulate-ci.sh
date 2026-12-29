#!/bin/bash
# Lab 14: simulate CI runs on ephemeral runners and measure the sstate reuse.
#
# Run it in a build directory, with the build environment loaded:
#   simulate-ci.sh [-t target] [-w workdir] [-k] [-n]
#
#   -t  what to build (default: training-hello)
#   -w  where to put the shared cache and the runners (default: ./ci-sim)
#   -k  keep the shared cache of an earlier call
#   -n  start from nothing: do not use the objects of the current build directory
#
# Three runs, each in a new build directory that is deleted afterwards:
#   1 writer  protected branch, the shared cache is empty and the target has changed
#   2 writer  protected branch, same commit
#   3 reader  merge request: own SSTATE_DIR, the shared cache is a read-only mirror
#
# The toolchain is not the subject of the lab. Without -n, all runs also read the
# SSTATE_DIR and the hash equivalence data of the current build directory, so that
# only the changed target is missing in run 1.
set -eu

target=training-hello
work=$PWD/ci-sim
keep=no
seed=yes
while getopts t:w:kn opt; do
    case $opt in
        t) target=$OPTARG ;;
        w) work=$OPTARG ;;
        k) keep=yes ;;
        n) seed=no ;;
        *) exit 2 ;;
    esac
done

command -v bitbake >/dev/null || { echo "Load the build environment first" >&2; exit 2; }
[ -f conf/bblayers.conf ] || { echo "Run this in a build directory" >&2; exit 2; }

base=$PWD
cache=$work/cache
[ "$keep" = yes ] || rm -rf "$cache"
mkdir -p "$cache/sstate" "$cache/hashserv"
work=$(cd "$work" && pwd)
cache=$work/cache
results=$work/results.txt
hash_port=${HASH_PORT:-8687}
http_port=${HTTP_PORT:-8688}

get() { bitbake-getvar --value --ignore-undefined "$1" 2>/dev/null | tail -n 1; }

# Settings of the current build that every run inherits.
upstream=$(get BB_HASHSERVE_UPSTREAM)
mirrors=$(get SSTATE_MIRRORS)
commit=$(date +%s)

if [ "$seed" = yes ]; then
    mirrors="file://.* file://$(get SSTATE_DIR)/PATH $mirrors"
    db_dir=$(get BB_HASHSERVE_DB_DIR)
    db=${db_dir:-$(get PERSISTENT_DIR)}/hashserv.db
    [ -f "$db" ] || db=$(get CACHE)/hashserv.db
    # A server may have this database open: copy it with SQLite, not with cp.
    if [ -f "$db" ] && [ ! -f "$cache/hashserv/hashserv.db" ]; then
        python3 - "$db" "$cache/hashserv/hashserv.db" <<'EOF'
import sqlite3
import sys

source, copy = (sqlite3.connect(path) for path in sys.argv[1:3])
source.backup(copy)
EOF
    fi
fi

pids=
cleanup() { [ -z "$pids" ] || kill $pids 2>/dev/null || true; }
trap cleanup EXIT

# The infrastructure: one hash equivalence server and one HTTP server.
bitbake-hashserv --bind "ws://127.0.0.1:$hash_port" --database "$cache/hashserv/hashserv.db" \
    ${upstream:+--upstream "$upstream"} >"$work/hashserv.log" 2>&1 &
pids="$pids $!"
python3 -m http.server --bind 127.0.0.1 --directory "$cache/sstate" "$http_port" \
    >"$work/http.log" 2>&1 &
pids="$pids $!"
for try in 1 2 3 4 5 6 7 8 9 10; do
    bitbake-hashclient --address "ws://127.0.0.1:$hash_port" ping >/dev/null 2>&1 && break
    [ "$try" -lt 10 ] || { cat "$work/hashserv.log"; echo "The hash server did not start" >&2; exit 1; }
    sleep 1
done

run() { # number role
    local dir=$work/runner-$1 log=$work/run-$1.log start end
    rm -rf "$dir"
    mkdir -p "$dir"
    cp -r "$base/conf" "$dir/conf"
    # The commit under test: a new compiler option for the target only.
    echo "CFLAGS:append:pn-$target = \" -DCI_COMMIT=$commit\"" >>"$dir/conf/local.conf"

    if [ "$2" = writer ]; then
        cat >"$dir/role.conf" <<EOF
SSTATE_DIR = "$cache/sstate"
SSTATE_MIRRORS = "$mirrors"
BB_HASHSERVE = "ws://127.0.0.1:$hash_port"
EOF
    else
        cat >"$dir/role.conf" <<EOF
SSTATE_DIR = "$dir/sstate"
SSTATE_MIRRORS = "file://.* http://127.0.0.1:$http_port/PATH;downloadfilename=PATH $mirrors"
BB_HASHSERVE = "auto"
BB_HASHSERVE_UPSTREAM = "ws://127.0.0.1:$hash_port"
BB_HASHSERVE_DB_DIR = "$dir"
EOF
    fi

    echo "Run $1 ($2): building $target, log in $log"
    start=$(date +%s)
    (cd "$dir" && BUILDDIR=$dir BBPATH=$dir bitbake -R role.conf "$target") >"$log" 2>&1 ||
        { tail -n 30 "$log"; echo "Run $1 failed" >&2; exit 1; }
    end=$(date +%s)

    # Sstate summary: Wanted W Local L Mirrors M Missed X Current C (..% match, ..% complete)
    awk -v run="$1" -v role="$2" -v secs=$((end - start)) '
        /^Sstate summary:/ && !seen { w=$4; l=$6; m=$8; x=$10; seen=1 }
        /task do_compile: Started/ { c++ }
        END { printf "%-4s %-7s %7d %6d %8d %7d %9d %8d\n", run, role, w, l, m, x, c, secs }
    ' "$log" >>"$results"
    # An ephemeral runner disappears with everything it holds.
    rm -rf "$dir"
}

printf "%-4s %-7s %7s %6s %8s %7s %9s %8s\n" \
    Run Role Wanted Local Mirrors Missed Compiled Seconds >"$results"
run 1 writer
run 2 writer
run 3 reader
echo
cat "$results"
