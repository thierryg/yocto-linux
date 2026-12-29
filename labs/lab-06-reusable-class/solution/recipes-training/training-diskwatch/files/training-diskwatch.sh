#!/bin/sh
# SPDX-License-Identifier: MIT
# Check the root file system every minute and warn above a threshold.
while :; do
	used=$(df -P / | awk 'NR == 2 { sub("%", "", $5); print $5 }')
	if [ "$used" -ge "${THRESHOLD:-95}" ]; then
		echo "warning: root file system ${used}% full"
	else
		echo "root file system ${used}% full, threshold ${THRESHOLD:-95}%"
	fi
	sleep 60
done
