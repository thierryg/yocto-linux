#!/bin/sh
# Decide if this boot is good. Test what the product must always do.
fail() {
    echo "ACME: health check FAILED: $1"
    exit 1
}

mountpoint -q /data || fail "/data is not mounted"
mountpoint -q /bootenv || fail "/bootenv is not mounted"
systemctl is-active --quiet acme-telemetry || fail "telemetry is not running"
acme-telemetry --check /data/telemetry || fail "telemetry writes no record"
echo "ACME: health check passed"
