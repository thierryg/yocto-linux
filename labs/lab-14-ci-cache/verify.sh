#!/bin/sh
# Lab 14: check that the second run and the merge request reuse the shared cache.
# Run it in the build directory, with the build environment loaded.
set -eu

lab=$(cd "$(dirname "$0")" && pwd)
command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

work=$PWD/ci-verify
trap 'rm -rf "$work"' EXIT
"$lab/simulate-ci.sh" -w "$work" || { echo "FAIL: the simulation stopped"; exit 1; }

# Columns: Run Role Wanted Local Mirrors Missed Compiled Seconds
awk '
    function check(ok, text) { print (ok ? "PASS" : "FAIL") ": " text; if (!ok) bad = 1 }
    $1 == 1 { missed1 = $6; compiled1 = $7 }
    $1 == 2 { local2 = $4; missed2 = $6; compiled2 = $7 }
    $1 == 3 { missed3 = $6; mirrors3 = $5; compiled3 = $7 }
    END {
        check(compiled1 > 0, "run 1 starts with an empty cache and compiles " compiled1 " recipe(s)")
        check(local2 > 0 && missed2 < missed1 && compiled2 == 0, "run 2 restores " local2 " tasks from the shared cache and compiles nothing")
        check(mirrors3 > 0 && missed3 < missed1 && compiled3 == 0, "run 3 reads the shared cache as a mirror and compiles nothing")
        exit bad
    }
' "$work/results.txt"
