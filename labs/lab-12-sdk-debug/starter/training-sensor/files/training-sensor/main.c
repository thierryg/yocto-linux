/* SPDX-License-Identifier: MIT */
#include <stdio.h>
#include <greeting.h>
#include "stats.h"

int main(void)
{
	static const int samples[] = { 12, 20, 22, 26 };
	const size_t count = sizeof(samples) / sizeof(samples[0]);

	if (greeting_print("sensor"))
		return 1;

	/* The expected average is 20.00. */
	printf("average: %.2f\n", average(samples, count));
	return 0;
}
