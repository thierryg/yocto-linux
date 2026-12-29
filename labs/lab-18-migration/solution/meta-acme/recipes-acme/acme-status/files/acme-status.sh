#!/bin/sh
# SPDX-License-Identifier: MIT
# Print one status line for the journal.
. /etc/os-release
echo "$PRETTY_NAME, up $(cut -d. -f1 /proc/uptime) s, root $(df / | awk 'NR==2 {print $5}') used"
