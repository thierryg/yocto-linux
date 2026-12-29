#!/bin/sh
# Lab 17: decide if this boot is good. Test what the product must always do.
fail() {
    echo "LAB17: health check FAILED: $1"
    exit 1
}

mountpoint -q /data || fail "/data is not mounted"
mountpoint -q /bootenv || fail "/bootenv is not mounted"
training-hello health >/dev/null 2>&1 || fail "the application does not run"
echo "LAB17: health check passed"
