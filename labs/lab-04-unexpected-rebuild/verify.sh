#!/bin/sh
# Lab 4: check that the build ID no longer enters the signature of the recipe.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

signature() {
    echo "TRAINING_BUILD_ID:forcevariable = \"$1\"" > "$work/id.conf"
    bitbake -R "$work/id.conf" -S lockedsigs training-hello >/dev/null
    grep -o 'training-hello:do_compile:[0-9a-f]*' locked-sigs.inc
}

first=$(signature verify-1)
second=$(signature verify-2)
rm -f locked-sigs.inc

if [ "$first" != "$second" ]; then
    echo "FAIL: do_compile of training-hello still depends on TRAINING_BUILD_ID"
    exit 1
fi
echo "PASS: the build ID does not change the signature of training-hello"
