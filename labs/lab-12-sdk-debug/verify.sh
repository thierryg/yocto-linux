#!/bin/sh
# Lab 12: build the program with the SDK and stop at a breakpoint on the target.
# Usage: SDK=/path/to/sdk [TARGET=root@127.0.0.1] [PORT=2222] verify.sh
# The target must be running, with gdbserver and training-hello installed.
set -eu

lab=$(cd "$(dirname "$0")" && pwd)
target=${TARGET:-root@127.0.0.1}
port=${PORT:-2222}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fail() { echo "FAIL: $*"; exit 1; }

[ -n "${SDK:-}" ] || fail "set SDK to the directory where the SDK is installed"
env_script=$(ls "$SDK"/environment-setup-* 2>/dev/null | head -n 1)
[ -n "$env_script" ] || fail "no environment-setup script in $SDK"

# The environment script uses unset variables.
unset LD_LIBRARY_PATH
set +eu
. "$env_script"
set -eu

cmake -S "$lab/starter/training-sensor/files/training-sensor" -B "$work/build" -G Ninja \
      -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_FLAGS_DEBUG="-Og -g" >"$work/log" 2>&1 &&
    cmake --build "$work/build" >>"$work/log" 2>&1 || { cat "$work/log"; fail "the build failed"; }
$READELF -h "$work/build/training-sensor" | grep -q "Machine:.*AArch64" ||
    fail "training-sensor is not an AArch64 program"
echo "PASS: training-sensor cross-compiled with the SDK"

ssh_opts="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
# ssh with a redirection works without an sftp server on the target.
ssh $ssh_opts -p "$port" "$target" 'cat > /tmp/training-sensor && chmod 755 /tmp/training-sensor' \
    <"$work/build/training-sensor" || fail "cannot copy the program to $target, port $port"

$GDB -batch -nx \
    -ex "set sysroot $SDKTARGETSYSROOT" \
    -ex "target remote | ssh $ssh_opts -p $port $target gdbserver --once - /tmp/training-sensor" \
    -x "$lab/solution/debug.gdb" "$work/build/training-sensor" >"$work/gdb" 2>&1 || true

grep -q "^Breakpoint 1, average (" "$work/gdb" || { cat "$work/gdb"; fail "the breakpoint was not reached"; }
echo "PASS: breakpoint hit in average() on the target"
grep -q "{12, 20, 22, 26}" "$work/gdb" || { cat "$work/gdb"; fail "gdb cannot read the samples"; }
echo "PASS: gdb reads the variables of the program"
