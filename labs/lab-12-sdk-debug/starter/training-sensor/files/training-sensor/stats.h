/* SPDX-License-Identifier: MIT */
#ifndef STATS_H
#define STATS_H

#include <stddef.h>

/* Return the average of count samples, or 0 when there are none. */
double average(const int *samples, size_t count);

#endif
