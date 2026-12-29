#!/bin/sh
# SPDX-License-Identifier: MIT
# Print a line at a fixed interval. systemd sends it to the journal.
while :; do
	echo "alive, uptime $(cut -d' ' -f1 /proc/uptime) s"
	sleep "${INTERVAL:-60}"
done
