#!/bin/sh
# Lab 3: check the dependencies of graph-probe, and the critical path tool.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
build=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
status=0

# check <task> <dependency>: the graph of <task> must have an edge to <dependency>.
check() {
    # "bitbake -g" writes in the current folder: remove the old graph first.
    rm -f "$build/task-depends.dot"
    if bitbake -g graph-probe -c "$1" >"$work/log" 2>&1 &&
        grep -qF "\"graph-probe.do_$1\" -> \"$2\"" "$build/task-depends.dot"; then
        echo "PASS: do_$1 waits for $2"
    else
        echo "FAIL: do_$1 does not wait for $2"
        status=1
    fi
}

check probe graph-probe.do_compile
check probe_build zlib.do_populate_sysroot
check probe_run training-hello.do_packagedata
check probe_named quilt-native.do_populate_sysroot
check probe_all zlib.do_populate_lic

if python3 "$here/critical-path.py" "$build/task-depends.dot" | grep -q '^Critical path: '; then
    echo "PASS: critical-path.py reads the graph"
else
    echo "FAIL: critical-path.py cannot read the graph"
    status=1
fi
exit $status
