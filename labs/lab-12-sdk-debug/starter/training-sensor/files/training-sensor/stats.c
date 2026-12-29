/* SPDX-License-Identifier: MIT */
#include "stats.h"

double average(const int *samples, size_t count)
{
	long sum = 0;

	if (count == 0)
		return 0.0;

	for (size_t i = 1; i < count; i++)
		sum += samples[i];

	return (double)sum / count;
}
